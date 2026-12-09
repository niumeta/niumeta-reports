//! Member-table point representation and G1 aggregation (the per-signer hot path of P3-B §2.5 step 3).
//!
//! - zkVM: affine points as little-endian `u32` limbs, summed with the standard RISC Zero `risc0-bigint2` generic
//!   short-Weierstrass precompile (`ec::AffinePoint::add`, curve `y² = x³ + 4` over the BLS12-381 base field; result
//!   coordinates are checked `< p` by the precompile wrapper; equal-x cases are handled there: doubling or identity).
//! - native: blst `blst_p1_affine` + `blst_p1_add_or_double_affine`.
//!
//! Both backends compute the same group sum; the zkVM journal is compared byte for byte with the native run
//! (differential test). Table points were validated (on curve, in G1, not identity) when they entered the table.

use crate::blsffi::*;
use crate::{Reject, R};
use blst::blst_p1;

#[cfg(all(target_os = "zkvm", target_arch = "riscv32"))]
mod imp {
    use super::*;
    use risc0_bigint2::ec::{AffinePoint, Curve, WeierstrassCurve, EC_384_WIDTH_WORDS};

    /// BLS12-381 base field prime, little-endian u32 limbs.
    pub const P: [u32; 12] = [
        0xffffaaab, 0xb9feffff, 0xb153ffff, 0x1eabfffe, 0xf6b0f624, 0x6730d2a0, 0xf38512bf, 0x64774b84, 0x434bacd7,
        0x4b1ba7b6, 0x397fe69a, 0x1a0111ea,
    ];
    const B4: [u32; 12] = [4, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0];

    /// BLS12-381 G1 for the bigint2 precompile.
    #[derive(Debug, PartialEq, Eq)]
    pub enum Bls12G1 {}
    impl Curve<EC_384_WIDTH_WORDS> for Bls12G1 {
        const CURVE: &'static WeierstrassCurve<EC_384_WIDTH_WORDS> = &WeierstrassCurve::new(P, [0u32; 12], B4);
    }

    /// Table point.
    pub type Pt = AffinePoint<EC_384_WIDTH_WORDS, Bls12G1>;

    /// Big-endian 48 B → little-endian limbs. Takes a fixed-size array so every index is in range at compile time
    /// (the slice version paid a bounds check per byte; table read is ~815 k × 2 calls per proof).
    #[inline(always)]
    fn limbs(be: &[u8; 48]) -> [u32; 12] {
        let mut l = [0u32; 12];
        for (i, w) in l.iter_mut().enumerate() {
            let o = 44 - 4 * i;
            *w = u32::from_be_bytes([be[o], be[o + 1], be[o + 2], be[o + 3]]);
        }
        l
    }
    fn lt_p(l: &[u32; 12]) -> bool {
        for i in (0..12).rev() {
            if l[i] != P[i] {
                return l[i] < P[i];
            }
        }
        false
    }
    fn be(l: &[u32; 12], out: &mut [u8]) {
        for i in 0..12 {
            let o = 48 - 4 * (i + 1);
            out[o..o + 4].copy_from_slice(&l[i].to_be_bytes());
        }
    }

    #[inline]
    pub fn pt_from_xy(xy: &[u8; 96]) -> R<Pt> {
        let (xb, yb) = xy.split_at(48);
        let x = limbs(xb.try_into().map_err(|_| Reject::TableStructure)?);
        let y = limbs(yb.try_into().map_err(|_| Reject::TableStructure)?);
        if !lt_p(&x) || !lt_p(&y) {
            return Err(Reject::TableStructure);
        }
        Ok(Pt::new_unchecked(x, y))
    }
    pub fn pt_to_xy(p: &Pt) -> [u8; 96] {
        let mut o = [0u8; 96];
        if let Some(c) = p.as_u32s() {
            be(&c[0], &mut o[..48]);
            be(&c[1], &mut o[48..]);
        }
        o
    }

    /// Running sum (double-buffered: the precompile writes into the other buffer, no 100-byte copy per add).
    #[derive(Clone, Copy)]
    pub struct Acc {
        a: Pt,
        b: Pt,
        in_a: bool,
    }
    impl Acc {
        pub fn new() -> Self {
            Acc { a: Pt::IDENTITY, b: Pt::IDENTITY, in_a: true }
        }
        #[inline]
        pub fn add(&mut self, p: &Pt) {
            if self.in_a {
                self.a.add(p, &mut self.b);
            } else {
                self.b.add(p, &mut self.a);
            }
            self.in_a = !self.in_a;
        }
        fn cur(&self) -> &Pt {
            if self.in_a {
                &self.a
            } else {
                &self.b
            }
        }
        pub fn to_g1(&self) -> R<blst_p1> {
            if self.cur().is_identity() {
                return Ok(blst_p1::default());
            }
            let a = p1_deserialize(&pt_to_xy(self.cur())).ok_or(Reject::Signature)?;
            Ok(p1_from_affine(&a))
        }
    }
}

#[cfg(not(all(target_os = "zkvm", target_arch = "riscv32")))]
mod imp {
    use super::*;
    use blst::blst_p1_affine;

    /// Table point.
    pub type Pt = blst_p1_affine;

    /// Exactly the guest's table-read check: both coordinates `< p` (no curve / subgroup / identity check).
    pub fn pt_from_xy(xy: &[u8; 96]) -> R<Pt> {
        if !lt_p_be(&xy[..48]) || !lt_p_be(&xy[48..]) {
            return Err(Reject::TableStructure);
        }
        Ok(p1_affine_unchecked(xy))
    }
    pub fn pt_to_xy(p: &Pt) -> [u8; 96] {
        p1_xy_raw(p)
    }

    /// Running sum.
    #[derive(Clone, Copy)]
    pub struct Acc(blst_p1);
    impl Acc {
        pub fn new() -> Self {
            Acc(blst_p1::default())
        }
        #[inline]
        pub fn add(&mut self, p: &Pt) {
            self.0 = p1_add_affine(&self.0, p);
        }
        pub fn to_g1(&self) -> R<blst_p1> {
            Ok(self.0)
        }
    }
}

pub use imp::{pt_from_xy, pt_to_xy, Acc, Pt};

/// BLS12-381 base field prime, big-endian.
pub const P_BE: [u8; 48] = [
    0x1a, 0x01, 0x11, 0xea, 0x39, 0x7f, 0xe6, 0x9a, 0x4b, 0x1b, 0xa7, 0xb6, 0x43, 0x4b, 0xac, 0xd7, 0x64, 0x77, 0x4b, 0x84,
    0xf3, 0x85, 0x12, 0xbf, 0x67, 0x30, 0xd2, 0xa0, 0xf6, 0xb0, 0xf6, 0x24, 0x1e, 0xab, 0xff, 0xfe, 0xb1, 0x53, 0xff, 0xff,
    0xb9, 0xfe, 0xff, 0xff, 0xff, 0xff, 0xaa, 0xab,
];

/// Big-endian 48-byte value `< p`?
pub fn lt_p_be(b: &[u8]) -> bool {
    b[..48] < P_BE[..]
}

/// Compressed encoding of a table point (P-14 cross-check).
pub fn pt_compress(p: &Pt) -> R<[u8; 48]> {
    let a = p1_deserialize(&pt_to_xy(p)).ok_or(Reject::CrossCheck)?;
    Ok(p1_compress(&a))
}
