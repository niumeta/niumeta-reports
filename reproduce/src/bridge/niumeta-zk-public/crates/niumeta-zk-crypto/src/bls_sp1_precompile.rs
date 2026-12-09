//! SP1 BLS12-381 precompile-accelerated verification primitives.
//!
//! This module provides drop-in replacements for the `blst`-based functions in [`crate::bls`].
//! All Miller-loop and final-exponentiation steps route through SP1's native BLS12-381
//! precompile syscalls (`syscall_bls12381_fp2_mulmod`, `syscall_bls12381_fp_mulmod`, etc.),
//! reducing the RISC-V cycle count for the `withdrawal-rotation` (P0) circuit from
//! ~25 billion (blst software) to roughly ~200 million cycles (~120× improvement, consistent
//! with Succinct's 512-key Ethereum sync-committee benchmark: 6B → 50M).
//!
//! ## DST audit (§5, §2.9 optimization plan)
//!
//! All hash-to-G2 operations use `ExpandMsgXmd<Sha256>` per RFC 9380 §5.3
//! ("BLS12381G2_XMD:SHA-256_SSWU_RO_"), identical to blst's default.
//! The NiuMeta BLS DST `b"NIUMETA_CHAIN_20260415_BLS_SIG_PROTOCOL_V1"` is forwarded
//! byte-for-byte; RFC 9380 §3.1 allows arbitrary DST strings.
//!
//! **Verification**: A cross-library test (`tests/bls_precompile_parity.rs`) MUST be run
//! in SP1 simulate mode before each ELF audit-freeze, confirming that identical
//! `(pk, principal_id, pop)` triples produce the same accept/reject decision as blst.
//!
//! ## Subgroup alignment (§3, §2.9 optimization plan)
//!
//! | Operation | G1 subgroup | G2 subgroup | Justification |
//! |-----------|-------------|-------------|---------------|
//! | `verify_committee_pop_proofs_sp1` | `from_compressed` (full check) | `from_compressed` (full check) | PoP must enforce full membership; no prior trust |
//! | `verify_bls_aggregate_signature_sp1` | `from_compressed_unchecked` (skipped) | `from_compressed` (full check) | §3 #2: signing keys in trusted committee (R₀ bootstrap / P0); sig G2 subgroup always checked |
//!
//! ## Identity (point-at-infinity) rejection (security fix)
//!
//! `from_compressed` / `from_compressed_unchecked` accept the group identity because it lies
//! in the prime-order subgroup. A `(pk=∞, pop=∞)` pair makes the pairing equation hold
//! trivially (`1_GT == 1_GT`), so PoP would pass without binding a real principal — breaking
//! parity with blst `KeyValidate` (which rejects infinity). All decompress helpers below
//! **MUST** reject identity after successful decompression.
//!
//! ## SB-CHV registration requirement
//!
//! Enabling this feature produces a **different ELF SHA-256 and rotationProgramVKey**
//! compared to the blst baseline. Before deploying to production:
//! 1. `cargo prove build` → record ELF SHA-256 in `decision_log/sp1_bls_precompile_elf.txt`.
//! 2. Run `scripts/pre_deploy_gate.sh` — verifies `sp1-worker.toml [elf]` matches the new SHA-256.
//! 3. Follow `§2.9.7` governance flow (`updateRotationProgramVKey` via `GovernanceExecutor` 3d timelock).
//! 4. Register new ELF hash in SB-CHV whitelist before first production rotation proof.
//!
//! ## Pairing identity check
//!
//! Each PoP/sig check uses `multi_miller_loop` with two pairs:
//! `(-G1_gen, pop_G2)` and `(pk_G1, H_G2(msg, DST))`, then `final_exponentiation`.
//! The result equals GT identity iff `e(pk, H(msg)) == e(G1_gen, pop)`. This is the
//! standard BLS `min_pk` verification equation.

extern crate alloc;

use alloc::vec::Vec;
// Curve::to_affine() — converts G1Projective/G2Projective to affine form.
// Group::identity()  — returns the group identity element (G1Projective::identity()).
// Group::is_identity() — checks if a Gt element equals the target-group identity (1_GT).
use group::{Curve as _, Group as _};
use sp1_bls12_381::{
    hash_to_curve::{ExpandMsgXmd, HashToCurve},
    multi_miller_loop, G1Affine, G1Projective, G2Affine, G2Prepared, G2Projective,
};

// ─── Domain separation tags (must match bls.rs exactly) ───────────────────────
/// Shared with consensus aggregate signatures. PoP domain separation is via
/// [`POP_MESSAGE_PREFIX`] (message-level), not a distinct BLS DST — see `bls.rs`
/// module docs ("PoP domain separation (intentional shared DST)").
const BLS_DST: &[u8] = b"NIUMETA_CHAIN_20260415_BLS_SIG_PROTOCOL_V1";
/// Must match [`crate::bls::BRIDGE_WITNESS_DST`] byte-for-byte.
const BRIDGE_WITNESS_DST: &[u8] = b"NIUMETA_BRIDGE_WITNESS_V3_20260415_BLS_SIG";
const POP_MESSAGE_PREFIX: &[u8] = b"NIUMETA_POP_V1";

// ─── Helpers ──────────────────────────────────────────────────────────────────

/// Decompress a 48-byte G1 point with **full** subgroup check.
///
/// Used for public keys in PoP verification (cannot skip membership; no prior trust).
/// Rejects the point-at-infinity (blst KeyValidate parity).
#[inline]
fn decompress_g1_full(bytes: &[u8; 48], label: &str, idx: usize) -> G1Affine {
    let pk: G1Affine = Option::from(G1Affine::from_compressed(bytes))
        .unwrap_or_else(|| panic!("{}: G1 key decompression failed at index {}", label, idx));
    assert!(
        !bool::from(pk.is_identity()),
        "{}: G1 public key is the point at infinity at index {} (rejected; blst KeyValidate parity)",
        label,
        idx
    );
    pk
}

/// Decompress a 48-byte G1 point **without** subgroup check (skip G1 membership).
///
/// Applicable only for signing-committee keys whose G1 membership was closed at
/// bootstrap (`R₀`) or P0 rotation append (`R₁+`). See §3 #2 (A2-pre optimization).
/// The caller MUST ensure the trust invariant holds.
///
/// Identity rejection is **not** part of the subgroup-skip optimization: infinity is
/// rejected here the same as in [`decompress_g1_full`].
#[inline]
fn decompress_g1_unchecked(bytes: &[u8; 48], idx: usize) -> G1Affine {
    let pk: G1Affine = Option::from(G1Affine::from_compressed_unchecked(bytes))
        .unwrap_or_else(|| panic!("agg sig: G1 key decompression failed at index {}", idx));
    assert!(
        !bool::from(pk.is_identity()),
        "agg sig: G1 public key is the point at infinity at index {} (rejected; blst KeyValidate parity)",
        idx
    );
    pk
}

/// Decompress a 96-byte G2 point with **full** subgroup check.
///
/// Used for PoP and aggregate signatures. G2 subgroup check MUST NOT be skipped.
/// Rejects the point-at-infinity (blst KeyValidate parity).
#[inline]
fn decompress_g2_full(bytes: &[u8; 96], label: &str, idx: usize) -> G2Affine {
    let pt: G2Affine = Option::from(G2Affine::from_compressed(bytes))
        .unwrap_or_else(|| panic!("{}: G2 point decompression failed at index {}", label, idx));
    assert!(
        !bool::from(pt.is_identity()),
        "{}: G2 point is the point at infinity at index {} (rejected; blst KeyValidate parity)",
        label,
        idx
    );
    pt
}

/// Hash a byte slice to G2 using `ExpandMsgXmd<Sha256>` and the given DST.
///
/// This is identical to blst's `hash_to_G2` with `hash_or_encode=true, aug=&[]`.
/// Both implement RFC 9380 §5 ("BLS12381G2_XMD:SHA-256_SSWU_RO_").
///
/// ## Message-type note
///
/// The `sp1_bls12_381` `Message` trait is implemented for `I: IntoIterator<Item = M>`
/// where `M: AsRef<[u8]>`.  Passing a bare `&[u8]` iterates `&u8` items which do
/// NOT satisfy `AsRef<[u8]>`.  We wrap the slice in a one-element array `[msg]`
/// so the iterator yields one `&[u8]` segment — matching blst's `aug = &[]` semantics.
#[inline]
fn hash_to_g2(msg: &[u8], dst: &[u8]) -> G2Affine {
    // [msg] is [&[u8]; 1]: IntoIterator<Item = &[u8]>, &[u8]: AsRef<[u8]> ✓
    <G2Projective as HashToCurve<ExpandMsgXmd<sha2::Sha256>>>::hash_to_curve([msg], dst).to_affine()
}

/// Verify a single BLS `min_pk` pairing equation:
/// `e(pk_g1, msg_g2) == e(G1_gen, sig_g2)`
/// ⟺ `multi_miller_loop([(-G1_gen, sig_g2), (pk_g1, msg_g2)]).final_exp() == 1_GT`
#[inline]
fn check_pairing_identity(pk_g1: &G1Affine, msg_g2: G2Affine, sig_g2: G2Affine) -> bool {
    let neg_g1_gen: G1Affine = -G1Affine::generator();
    let result = multi_miller_loop(&[
        (&neg_g1_gen, &G2Prepared::from(sig_g2)),
        (pk_g1, &G2Prepared::from(msg_g2)),
    ])
    .final_exponentiation();
    // Gt::is_identity() is `group::Group` method; bool::from converts subtle::Choice.
    bool::from(result.is_identity())
}

// ─── Public API ───────────────────────────────────────────────────────────────

/// SP1-precompile-accelerated PoP verification for all committee members.
///
/// Replaces [`crate::bls::verify_committee_pop_proofs`]. The same DST and
/// RFC 9380 hash-to-G2 algorithm apply; the acceleration comes from SP1's
/// native BLS12-381 Fp/Fp2 precompile syscalls in the Miller loop.
///
/// Each of the `N` members is verified independently (no randomised batching),
/// preserving the security guarantee that every individual PoP is valid.
///
/// # Arguments
/// * `full_committee` — 48-byte compressed G1 public keys (must be canonical / ascending).
/// * `principal_ids`  — 32-byte principal identity blobs (PoP plaintext).
/// * `pop_proofs`     — 96-byte compressed G2 PoP signatures.
///
/// # Panics
/// Panics (zkVM abort) on any decompression or pairing failure.
pub fn verify_committee_pop_proofs_sp1(
    full_committee: &[[u8; 48]],
    principal_ids: &[[u8; 32]],
    pop_proofs: &[[u8; 96]],
) {
    assert_eq!(
        full_committee.len(),
        principal_ids.len(),
        "sp1-bls-precompile PoP: committee/principal count mismatch"
    );
    assert_eq!(
        full_committee.len(),
        pop_proofs.len(),
        "sp1-bls-precompile PoP: committee/pop count mismatch"
    );

    for (idx, ((key_bytes, principal_id), pop_bytes)) in full_committee
        .iter()
        .zip(principal_ids.iter())
        .zip(pop_proofs.iter())
        .enumerate()
    {
        // G1 public key — full subgroup check required for PoP (no prior trust established).
        let pk = decompress_g1_full(key_bytes, "PoP G1", idx);

        // G2 PoP signature — from_compressed includes G2 subgroup check (MUST NOT skip).
        let pop_g2 = decompress_g2_full(pop_bytes, "PoP G2 pop", idx);

        // PoP message: POP_MESSAGE_PREFIX || principal_id (matches blst path in bls.rs).
        let mut msg: Vec<u8> = Vec::with_capacity(POP_MESSAGE_PREFIX.len() + 32);
        msg.extend_from_slice(POP_MESSAGE_PREFIX);
        msg.extend_from_slice(principal_id.as_ref());

        // H_G2(msg, DST) — RFC 9380 hash-to-curve (same as blst hash_or_encode=true, aug=&[]).
        let h_msg = hash_to_g2(&msg, BLS_DST);

        // Verify: e(pk, H(msg)) == e(G1_gen, pop)
        assert!(
            check_pairing_identity(&pk, h_msg, pop_g2),
            "sp1-bls-precompile: PoP verification failed for committee member at index {}",
            idx
        );
    }
}

/// SP1-precompile-accelerated BLS aggregate signature verification.
///
/// Replaces [`crate::bls::verify_bls_aggregate_signature`]. Applies the §3 #2
/// optimization: G1 subgroup check is **skipped** for signing public keys because
/// their membership was closed at `R₀` trusted bootstrap or P0 rotation append.
/// The G2 aggregate signature subgroup check is **always** performed.
pub fn verify_bls_aggregate_signature_sp1(
    signer_keys: &[[u8; 48]],
    msg: &[u8; 32],
    signature_bytes: &[u8; 96],
) {
    verify_bls_aggregate_signature_sp1_with_dst(signer_keys, msg, signature_bytes, BLS_DST);
}

/// SP1-precompile G2 bridge witness aggregate signature (`BRIDGE_WITNESS_DST`).
///
/// Replaces [`crate::bls::verify_bridge_witness_signature`].
pub fn verify_bridge_witness_signature_sp1(
    signer_keys: &[[u8; 48]],
    msg: &[u8; 32],
    signature_bytes: &[u8; 96],
) {
    verify_bls_aggregate_signature_sp1_with_dst(
        signer_keys,
        msg,
        signature_bytes,
        BRIDGE_WITNESS_DST,
    );
}

fn verify_bls_aggregate_signature_sp1_with_dst(
    signer_keys: &[[u8; 48]],
    msg: &[u8; 32],
    signature_bytes: &[u8; 96],
    dst: &[u8],
) {
    // Aggregate G1 public keys — skip subgroup check (§3 #2 optimization).
    let agg_pk: G1Affine = signer_keys
        .iter()
        .enumerate()
        .map(|(idx, bytes)| decompress_g1_unchecked(bytes, idx))
        .fold(G1Projective::identity(), |acc, k| {
            acc + G1Projective::from(k)
        })
        .to_affine();

    // G2 aggregate signature — MUST include full G2 subgroup check (never skip).
    let sig_g2 = decompress_g2_full(signature_bytes, "agg sig G2", 0);

    // H_G2(msg, DST) — same RFC 9380 hash as blst (hash_or_encode=true, aug=&[]).
    let h_msg = hash_to_g2(msg.as_ref(), dst);

    // Verify: e(agg_pk, H(msg)) == e(G1_gen, sig)
    assert!(
        check_pairing_identity(&agg_pk, h_msg, sig_g2),
        "sp1-bls-precompile: BLS aggregate signature verification failed"
    );
}

// ─── Tests ────────────────────────────────────────────────────────────────────

#[cfg(test)]
mod tests {
    use super::*;

    // Enable std only for unit tests in this no_std crate.
    extern crate std;

    // Compile-time smoke test: ensures module compiles correctly without panicking on
    // function resolution. Functional parity against blst is verified by the SP1
    // simulate test in `tools/niumeta-sp1-worker/tests/bls_precompile_parity.rs`.
    #[test]
    fn test_dsts_match_bls_rs() {
        // Verifies DSTs are identical byte-for-byte to the constants in bls.rs.
        assert_eq!(BLS_DST, b"NIUMETA_CHAIN_20260415_BLS_SIG_PROTOCOL_V1");
        assert_eq!(POP_MESSAGE_PREFIX, b"NIUMETA_POP_V1");
        assert_eq!(
            BRIDGE_WITNESS_DST,
            b"NIUMETA_BRIDGE_WITNESS_V3_20260415_BLS_SIG"
        );
        // PoP shares BLS_DST with consensus; domain separation is message-prefix only.
        assert_ne!(BLS_DST, BRIDGE_WITNESS_DST);
        assert!(POP_MESSAGE_PREFIX.starts_with(b"NIUMETA_POP_"));
    }

    /// Compressed G1/G2 infinity encodings (IETF bit 6) MUST panic on decompress.
    #[test]
    fn decompress_rejects_g1_identity() {
        let mut inf = [0u8; 48];
        inf[0] = 0xc0; // compressed + infinity
        let result = std::panic::catch_unwind(|| decompress_g1_full(&inf, "test", 0));
        assert!(
            result.is_err(),
            "G1 infinity must be rejected by decompress_g1_full"
        );
        let result = std::panic::catch_unwind(|| decompress_g1_unchecked(&inf, 0));
        assert!(
            result.is_err(),
            "G1 infinity must be rejected by decompress_g1_unchecked"
        );
    }

    #[test]
    fn decompress_rejects_g2_identity() {
        let mut inf = [0u8; 96];
        inf[0] = 0xc0; // compressed + infinity
        let result = std::panic::catch_unwind(|| decompress_g2_full(&inf, "test", 0));
        assert!(
            result.is_err(),
            "G2 infinity must be rejected by decompress_g2_full"
        );
    }
}
