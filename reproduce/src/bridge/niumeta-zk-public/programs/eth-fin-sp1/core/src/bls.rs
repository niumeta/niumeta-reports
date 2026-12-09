//! BLS12-381 for FastAggregateVerify, POP suite `BLS_SIG_BLS12381G2_XMD:SHA-256_SSWU_RO_POP_` (P-4).
//! Library: `sp1_bls12_381` (zkcrypto lineage + SP1 precompiles; P3-B §4.2 column A). G1 aggregation and the
//! 128-bit scalar multiplications call the `BLS12381_ADD / DOUBLE` precompiles directly in the guest.

use crate::err::{Error, R};
use alloc::vec::Vec;
use sp1_bls12_381::hash_to_curve::{ExpandMsgXmd, HashToCurve};
#[cfg(not(target_os = "zkvm"))]
use sp1_bls12_381::G1Projective;
use sp1_bls12_381::{multi_miller_loop, G1Affine, G2Affine, G2Prepared, G2Projective, Gt};

pub const DST: &[u8] = b"BLS_SIG_BLS12381G2_XMD:SHA-256_SSWU_RO_POP_";

/// Affine G1 point in the precompile layout: x as 6 little-endian u64 limbs, then y (canonical, non-Montgomery).
/// Only ever holds points that passed [`check_pk`] (on curve, in G1, not infinity).
pub type RawPk = [u64; 12];

pub fn raw_from_be(xy: &[u8; 96]) -> RawPk {
    let mut o = [0u64; 12];
    for c in 0..2 {
        for i in 0..6 {
            let s = 48 * c + 48 - 8 * (i + 1);
            o[6 * c + i] = u64::from_be_bytes(xy[s..s + 8].try_into().unwrap());
        }
    }
    o
}

pub fn raw_to_be(p: &RawPk) -> [u8; 96] {
    let mut b = [0u8; 96];
    for c in 0..2 {
        for i in 0..6 {
            let s = 48 * c + 48 - 8 * (i + 1);
            b[s..s + 8].copy_from_slice(&p[6 * c + i].to_be_bytes());
        }
    }
    b
}

/// BLS12-381 base field modulus p, big-endian.
pub const P_BE: [u8; 48] = [
    0x1a, 0x01, 0x11, 0xea, 0x39, 0x7f, 0xe6, 0x9a, 0x4b, 0x1b, 0xa7, 0xb6, 0x43, 0x4b, 0xac, 0xd7, 0x64, 0x77, 0x4b, 0x84,
    0xf3, 0x85, 0x12, 0xbf, 0x67, 0x30, 0xd2, 0xa0, 0xf6, 0xb0, 0xf6, 0x24, 0x1e, 0xab, 0xff, 0xfe, 0xb1, 0x53, 0xff, 0xff,
    0xb9, 0xfe, 0xff, 0xff, 0xff, 0xff, 0xaa, 0xab,
];

/// 48-byte big-endian integer < p.
pub fn fp_canonical_be(x: &[u8]) -> bool {
    x < &P_BE[..]
}

/// P3-B §2.2 record constraint: (x, y) canonical (< p), on the curve, in G1, not infinity, and
/// `compress(x, y) == pubkey` (SSZ `Validator.pubkey`).
pub fn check_pk(xy: &[u8; 96], pubkey: &[u8; 48]) -> R<RawPk> {
    if xy[0] & 0xe0 != 0 {
        return Err(Error::PubkeyInvalid); // flag bits are not part of a canonical coordinate
    }
    let p = G1Affine::from_uncompressed(xy);
    if bool::from(p.is_none()) {
        return Err(Error::PubkeyInvalid);
    }
    let p = p.unwrap();
    if bool::from(p.is_identity()) || p.to_compressed() != *pubkey {
        return Err(Error::PubkeyInvalid);
    }
    Ok(raw_from_be(xy))
}

/// `compress(raw)` — used by the P-14 cross-check on opened indices.
pub fn compress_raw(p: &RawPk) -> [u8; 48] {
    to_g1(p).to_compressed()
}

pub fn to_g1(p: &RawPk) -> G1Affine {
    G1Affine::from_uncompressed_unchecked(&raw_to_be(p)).unwrap()
}

#[cfg(not(target_os = "zkvm"))]
fn from_g1(a: &G1Affine) -> RawPk {
    raw_from_be(&a.to_uncompressed())
}

// ───────────────────────── G1 accumulation ─────────────────────────

/// Sum of G1 points (identity allowed as an intermediate value).
#[cfg(target_os = "zkvm")]
pub struct Agg {
    acc: RawPk,
    nonzero: bool,
}

#[cfg(target_os = "zkvm")]
impl Agg {
    pub fn new() -> Self {
        Agg { acc: [0; 12], nonzero: false }
    }
    #[inline(always)]
    pub fn add(&mut self, p: &RawPk) {
        if !self.nonzero {
            self.acc = *p;
            self.nonzero = true;
        } else if self.acc[..6] != p[..6] {
            // x differ ⇒ P ≠ ±Q: the precompile's precondition holds
            unsafe { sp1_lib::syscall_bls12381_add(&mut self.acc, p) };
        } else if self.acc[6..] == p[6..] {
            unsafe { sp1_lib::syscall_bls12381_double(&mut self.acc) };
        } else {
            self.nonzero = false; // P + (−P) = O
        }
    }
    pub fn finish(&self) -> Option<RawPk> {
        if self.nonzero {
            Some(self.acc)
        } else {
            None
        }
    }
}

#[cfg(not(target_os = "zkvm"))]
pub struct Agg {
    acc: G1Projective,
}

#[cfg(not(target_os = "zkvm"))]
impl Agg {
    pub fn new() -> Self {
        Agg { acc: G1Projective::identity() }
    }
    pub fn add(&mut self, p: &RawPk) {
        self.acc = self.acc.add_mixed(&to_g1(p));
    }
    pub fn finish(&self) -> Option<RawPk> {
        let a = G1Affine::from(self.acc);
        if bool::from(a.is_identity()) {
            None
        } else {
            Some(from_g1(&a))
        }
    }
}

impl Default for Agg {
    fn default() -> Self {
        Self::new()
    }
}

/// `r · p` for a non-identity point p of prime order q and 1 ≤ r < 2^128 < q.
/// Guest: MSB-first double-and-add with the precompiles. Every intermediate is k·p with 2 ≤ k < q − 1, hence never
/// identity and never ±p, so the add precompile's precondition holds.
#[cfg(target_os = "zkvm")]
pub fn smul(p: &RawPk, r: u128) -> RawPk {
    debug_assert!(r != 0);
    let top = 127 - r.leading_zeros();
    let mut acc = *p;
    let mut b = top;
    while b > 0 {
        b -= 1;
        unsafe { sp1_lib::syscall_bls12381_double(&mut acc) };
        if (r >> b) & 1 == 1 {
            unsafe { sp1_lib::syscall_bls12381_add(&mut acc, p) };
        }
    }
    acc
}

#[cfg(not(target_os = "zkvm"))]
pub fn smul(p: &RawPk, r: u128) -> RawPk {
    let s = sp1_bls12_381::Scalar::from_raw([r as u64, (r >> 64) as u64, 0, 0]);
    from_g1(&G1Affine::from(G1Projective::from(to_g1(p)) * s))
}

// ───────────────────────── G2 / pairing ─────────────────────────

/// Signature: valid compressed encoding, on curve, in G2 (`from_compressed` does the subgroup check), not infinity.
pub fn decode_sig(s: &[u8; 96]) -> R<G2Affine> {
    let p = G2Affine::from_compressed(s);
    if bool::from(p.is_none()) {
        return Err(Error::Signature);
    }
    let p = p.unwrap();
    if bool::from(p.is_identity()) {
        return Err(Error::Signature);
    }
    Ok(p)
}

pub fn hash_to_g2(msg: &[u8; 32]) -> G2Affine {
    let m: &[u8] = msg;
    G2Affine::from(<G2Projective as HashToCurve<ExpandMsgXmd<sha2::Sha256>>>::hash_to_curve([m], DST))
}

/// Σ r_i · σ_i (Straus, 4-bit windows, 128-bit scalars).
pub fn g2_msm(pts: &[G2Affine], sc: &[u128]) -> G2Projective {
    let tables: Vec<[G2Projective; 16]> = pts
        .iter()
        .map(|p| {
            let mut t = [G2Projective::identity(); 16];
            let pp = G2Projective::from(p);
            for j in 1..16 {
                t[j] = t[j - 1] + pp;
            }
            t
        })
        .collect();
    let mut acc = G2Projective::identity();
    let mut started = false;
    for w in (0..32).rev() {
        if started {
            for _ in 0..4 {
                acc = acc.double();
            }
        }
        for (k, s) in sc.iter().enumerate() {
            let d = ((s >> (4 * w)) & 15) as usize;
            if d != 0 {
                acc = if started { acc + tables[k][d] } else { tables[k][d] };
                started = true;
            }
        }
    }
    acc
}

/// Π_m e(A_m, H_m) · e(−g1, S) == 1, where A_m = Σ_{i∈m} r_i·apk_i (None = identity) and S = Σ r_i·σ_i.
pub fn batch_pairing_ok(groups: &[(Option<RawPk>, G2Affine)], sig_sum: &G2Projective) -> bool {
    let g1s: Vec<G1Affine> = groups.iter().filter_map(|(a, _)| a.as_ref().map(to_g1)).collect();
    let hs: Vec<G2Prepared> = groups.iter().filter(|(a, _)| a.is_some()).map(|(_, h)| G2Prepared::from(*h)).collect();
    let s = G2Affine::from(sig_sum);
    let neg_g = -G1Affine::generator();
    let sp = G2Prepared::from(s);
    let mut terms: Vec<(&G1Affine, &G2Prepared)> = g1s.iter().zip(hs.iter()).collect();
    if !bool::from(s.is_identity()) {
        terms.push((&neg_g, &sp));
    }
    if terms.is_empty() {
        return true;
    }
    multi_miller_loop(&terms).final_exponentiation() == Gt::identity()
}

/// Unbatched FastAggregateVerify core (§2.5.1 (e)): e(PK, H(m)) == e(g1, σ). Used by the host assembler and by the
/// test-vector harness; the guest uses the batched form (g).
pub fn verify_one(apk: &RawPk, msg: &[u8; 32], sig: &G2Affine) -> bool {
    let h = G2Prepared::from(hash_to_g2(msg));
    let s = G2Prepared::from(*sig);
    let pk = to_g1(apk);
    let ng = -G1Affine::generator();
    multi_miller_loop(&[(&pk, &h), (&ng, &s)]).final_exponentiation() == Gt::identity()
}

/// §2.5.1 (a) for a G1 public key: compressed, not infinity, x < p, on curve, sign, in G1 (library decode).
pub fn decode_pk(pk: &[u8; 48]) -> R<RawPk> {
    let p = G1Affine::from_compressed(pk);
    if bool::from(p.is_none()) {
        return Err(Error::PubkeyInvalid);
    }
    let p = p.unwrap();
    if bool::from(p.is_identity()) {
        return Err(Error::PubkeyInvalid);
    }
    Ok(raw_from_be(&p.to_uncompressed()))
}
