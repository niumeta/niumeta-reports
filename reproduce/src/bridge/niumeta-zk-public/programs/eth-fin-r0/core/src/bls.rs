//! BLS12-381, ciphersuite `BLS_SIG_BLS12381G2_XMD:SHA-256_SSWU_RO_POP_` (P3-B §2.5 step 3, P-4, P-13),
//! implemented on **supranational blst** (P3-B §4.2; user-approved item 12: no zkcrypto lineage shared with SP1).
//!
//! Semantics are blst `min_pk` as used by Ethereum clients:
//! - public keys: KeyValidate (canonical encoding, on curve, in G1, not identity) once, when a validator enters the
//!   member table; the prover supplies `y` and the guest checks it is the unique `y` of the compressed encoding;
//! - signatures: canonical, on curve, in G2 (`sig_groupcheck`), not identity; `y` likewise supplied;
//! - aggregate public key (sum of the listed keys) must not be identity;
//! - FastAggregateVerify of every attestation, checked as one blst `Pairing` over Fiat–Shamir-weighted terms:
//!   `e(g1, Σ r_k·σ_k) == Π_m e(Σ_{k: msg_k = m} r_k·PK_k, H(m))`, hash-to-curve by blst (`hash_or_encode = true`).

use crate::blsffi::*;
use crate::sha::{sha, Stream};
use crate::{Reject, R};
use alloc::vec::Vec;
use blst::{blst_fp12, blst_p1, blst_p1_affine, blst_p2, blst_p2_affine, p1_affines, p2_affines, Pairing, BLST_ERROR};

/// Ethereum attestation ciphersuite DST.
pub const DST: &[u8] = b"BLS_SIG_BLS12381G2_XMD:SHA-256_SSWU_RO_POP_";
/// Fiat–Shamir domain for batch coefficients (implementation-internal, not normative).
pub const FS_DOMAIN: &[u8] = b"NiuMeta_EthFinR0_BatchFS_v1";

/// KeyValidate a compressed pubkey given the prover-supplied affine `y` (big-endian, 48 B). Returns the validated
/// uncompressed `x ‖ y` (96 B). Equivalent to decompression + subgroup check: blst checks canonical coordinates and
/// the curve; recompressing must reproduce `pk48` byte for byte (flags, x, sign of y).
pub fn validate_pubkey_with_y(pk48: &[u8; 48], y48: &[u8; 48]) -> R<[u8; 96]> {
    if pk48[0] & 0x80 == 0 || pk48[0] & 0x40 != 0 {
        return Err(Reject::Pubkey);
    }
    let mut raw = [0u8; 96];
    raw[..48].copy_from_slice(pk48);
    raw[0] &= 0x1f;
    raw[48..].copy_from_slice(y48);
    let p = p1_deserialize(&raw).ok_or(Reject::Pubkey)?;
    if p1_affine_is_inf(&p) || !p1_in_g1(&p) || p1_compress(&p) != *pk48 {
        return Err(Reject::Pubkey);
    }
    Ok(raw)
}

/// Decode a signature given the prover-supplied affine `y` (Fp2, uncompressed-encoding order `c1 ‖ c0`, 96 B):
/// canonical, on curve, in G2, not identity, and recompression reproduces `sig` byte for byte.
pub fn decode_signature_with_y(sig: &[u8; 96], y: &[u8; 96]) -> R<blst_p2_affine> {
    if sig[0] & 0x80 == 0 || sig[0] & 0x40 != 0 {
        return Err(Reject::Signature);
    }
    let mut raw = [0u8; 192];
    raw[..96].copy_from_slice(sig);
    raw[0] &= 0x1f;
    raw[96..].copy_from_slice(y);
    let s = p2_deserialize(&raw).ok_or(Reject::Signature)?;
    if p2_affine_is_inf(&s) || !p2_in_g2(&s) || p2_compress(&s) != *sig {
        return Err(Reject::Signature);
    }
    Ok(s)
}

/// Decode a compressed signature without a hint (tests / host): blst `sig_validate(sig, true)`.
pub fn decode_signature(sig: &[u8; 96]) -> R<blst_p2_affine> {
    let s = blst::min_pk::Signature::sig_validate(sig, true).map_err(|_| Reject::Signature)?;
    let ser = s.serialize();
    let mut y = [0u8; 96];
    y.copy_from_slice(&ser[96..]);
    decode_signature_with_y(sig, &y)
}

/// One FastAggregateVerify instance inside a batch.
pub struct BatchItem {
    /// Σ of the listed attesters' public keys (projective)
    pub agg_pk: blst_p1,
    /// signing root (message)
    pub msg: [u8; 32],
    /// decoded signature
    pub sig: blst_p2_affine,
}

fn coeff(seed: &[u8; 32], k: usize) -> [u8; 16] {
    let d = sha(&[FS_DOMAIN, seed, &(k as u32).to_be_bytes()]);
    let mut r = [0u8; 16];
    r.copy_from_slice(&d[..16]);
    if r == [0u8; 16] {
        r[15] = 1;
    }
    r.reverse(); // blst scalars are little-endian; value = big-endian reading of the hash prefix
    r
}

/// Batched FastAggregateVerify over all items of one link. Coefficients are 128-bit,
/// `r_k = BE(SHA256(FS_DOMAIN ‖ seed ‖ be32(k))[..16])` (non-zero), `seed` committing to every leaf of the link
/// (P-13: never prover-chosen). Rejects an identity aggregate key.
pub fn batch_verify(items: &[BatchItem], seed: &[u8; 32]) -> R<()> {
    batch_verify_m(items, seed, &mut crate::run::NoMeter)
}

/// [`batch_verify`] with phase marks (profiling only).
pub fn batch_verify_m(items: &[BatchItem], seed: &[u8; 32], mt: &mut dyn crate::run::Meter) -> R<()> {
    if items.is_empty() {
        return Err(Reject::Signature);
    }
    let mut groups: Vec<([u8; 32], Vec<blst_p1>, Vec<u8>)> = Vec::new();
    let mut sigs: Vec<blst_p2> = Vec::with_capacity(items.len());
    let mut sig_sc: Vec<u8> = Vec::with_capacity(16 * items.len());
    for (k, it) in items.iter().enumerate() {
        if p1_is_inf(&it.agg_pk) {
            return Err(Reject::Signature);
        }
        let r = coeff(seed, k);
        sigs.push(p2_from_affine(&it.sig));
        sig_sc.extend_from_slice(&r);
        match groups.iter_mut().find(|(m, _, _)| *m == it.msg) {
            Some((_, ps, sc)) => {
                ps.push(it.agg_pk);
                sc.extend_from_slice(&r);
            }
            None => groups.push((it.msg, alloc::vec![it.agg_pk], r.to_vec())),
        }
    }
    let sig_sum = p2_to_affine(&p2_affines::from(&sigs).mult(&sig_sc, 128));
    if p2_affine_is_inf(&sig_sum) {
        return Err(Reject::Signature);
    }
    let mut pks: Vec<blst_p1_affine> = Vec::with_capacity(groups.len());
    for (_, ps, sc) in &groups {
        let p: blst_p1 = p1_affines::from(ps).mult(sc, 128);
        pks.push(p1_to_affine(&p));
    }
    mt.mark("batch_scalar_mults");
    let mut pairing = Pairing::new(true, DST);
    for ((m, _, _), pk) in groups.iter().zip(pks.iter()) {
        if pairing.aggregate(pk, false, &(), false, m, &[]) != BLST_ERROR::BLST_SUCCESS {
            return Err(Reject::Signature);
        }
    }
    mt.mark("batch_hash_to_g2_miller");
    pairing.commit();
    let mut gtsig = blst_fp12::default();
    Pairing::aggregated(&mut gtsig, &sig_sum);
    let ok = pairing.finalverify(Some(&gtsig));
    mt.mark("batch_final_exp");
    if !ok {
        return Err(Reject::Signature);
    }
    Ok(())
}

/// Seed of a link's Fiat–Shamir coefficients: SHA256 over all leaf hashes (in order).
pub fn fs_seed(leaves: &[[u8; 32]]) -> [u8; 32] {
    let mut s = Stream::new();
    s.update(FS_DOMAIN);
    s.update(&(leaves.len() as u32).to_be_bytes());
    for l in leaves {
        s.update(l);
    }
    s.finish()
}
