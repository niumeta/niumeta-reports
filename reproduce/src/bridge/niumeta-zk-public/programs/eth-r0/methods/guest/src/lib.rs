//! BLS12-381 (min-pk) for the guests, via RISC Zero's accelerated zkcrypto fork
//! (`bls12_381` v0.8.0-risczero.1). Hash-to-G2 = RFC 9380 `BLS12381G2_XMD:SHA-256_SSWU_RO_`.

use bls12_381::hash_to_curve::{ExpandMsgXmd, HashToCurve};
use bls12_381::{multi_miller_loop, G1Affine, G1Projective, G2Affine, G2Prepared, G2Projective, Gt};
use niumeta_eth_r0_core::{Bls, Key, B32, BRIDGE_DST, POP_DST, POP_PREFIX};

pub use niumeta_eth_r0_core as core;

pub struct ZkBls;

fn h2g2(msg: &[u8], dst: &[u8]) -> G2Affine {
    let p = <G2Projective as HashToCurve<ExpandMsgXmd<sha2_09::Sha256>>>::hash_to_curve(msg, dst);
    G2Affine::from(p)
}

/// Strict compressed G1, on-curve (implied by y recovery), no subgroup check, non-infinity.
fn g1_unchecked(pk: &Key) -> Option<G1Affine> {
    let p: Option<G1Affine> = G1Affine::from_compressed_unchecked(pk).into();
    p.filter(|p| !bool::from(p.is_identity()))
}

/// Strict compressed G1 with subgroup check, non-infinity.
fn g1_checked(pk: &Key) -> Option<G1Affine> {
    let p: Option<G1Affine> = G1Affine::from_compressed(pk).into();
    p.filter(|p| !bool::from(p.is_identity()))
}

/// Strict compressed G2 with subgroup check, non-infinity.
fn g2_checked(s: &[u8; 96]) -> Option<G2Affine> {
    let p: Option<G2Affine> = G2Affine::from_compressed(s).into();
    p.filter(|p| !bool::from(p.is_identity()))
}

/// `e(a, h) == e(g1, s)`  ⇔  `e(a, h) · e(−g1, s) == 1`.
fn pairing_eq(a: &G1Affine, h: &G2Affine, s: &G2Affine) -> bool {
    let ng1 = -G1Affine::generator();
    let hp = G2Prepared::from(*h);
    let sp = G2Prepared::from(*s);
    multi_miller_loop(&[(a, &hp), (&ng1, &sp)]).final_exponentiation() == Gt::identity()
}

impl Bls for ZkBls {
    fn g1_on_curve_uncompressed(pk: &Key) -> Option<[u8; 96]> {
        g1_unchecked(pk).map(|p| p.to_uncompressed())
    }

    fn verify_bridge_aggregate(pks: &[Key], msg: &[u8], sig: &[u8; 96]) -> bool {
        let Some(sig) = g2_checked(sig) else { return false };
        let mut acc = G1Projective::identity();
        for k in pks {
            let Some(p) = g1_unchecked(k) else { return false };
            acc += G1Projective::from(p);
        }
        let agg = G1Affine::from(acc);
        pairing_eq(&agg, &h2g2(msg, BRIDGE_DST), &sig)
    }

    fn verify_pop(pk: &Key, principal: &B32, pop: &[u8; 96]) -> bool {
        let Some(pk) = g1_checked(pk) else { return false };
        let Some(pop) = g2_checked(pop) else { return false };
        let mut m = Vec::with_capacity(POP_PREFIX.len() + 32);
        m.extend_from_slice(POP_PREFIX);
        m.extend_from_slice(principal);
        pairing_eq(&pk, &h2g2(&m, POP_DST), &pop)
    }
}

/// Reads all of stdin, runs `f`, commits the PV as the journal; any rule violation panics.
pub fn run(f: fn(&[u8]) -> Result<Vec<u8>, &'static str>) {
    use std::io::Read;
    let mut input = Vec::new();
    risc0_zkvm::guest::env::stdin().read_to_end(&mut input).expect("stdin");
    match f(&input) {
        Ok(pv) => risc0_zkvm::guest::env::commit_slice(&pv),
        Err(e) => panic!("reject: {e}"),
    }
}
