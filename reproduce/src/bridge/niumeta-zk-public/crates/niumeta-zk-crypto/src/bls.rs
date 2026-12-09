//! BLS12-381 aggregate-signature and Proof-of-Possession verification.
//!
//! All operations use the NiuMeta chain-bound BLS domain separation tag:
//! `"NIUMETA_CHAIN_20260415_BLS_SIG_PROTOCOL_V1"`.
//!
//! This is the same DST used by the NiuMeta consensus layer, ensuring that proofs
//! verified here correspond to real consensus decisions.
//!
//! ## PoP domain separation (intentional shared DST)
//!
//! PoP verification uses the **same** `BLS_DST` as consensus aggregate signatures, with
//! message-level separation via `POP_MESSAGE_PREFIX` (`NIUMETA_POP_V1 || principal_id`).
//! Bridge witness signatures use a **distinct** `BRIDGE_WITNESS_DST`. Changing PoP to a
//! separate BLS DST would invalidate every genesis / registered committee PoP across
//! consensus registration — out of scope for the withdrawal-ZK audit-freeze train; the
//! message-prefix model is the frozen SSoT (see `mc_crypto::zk_bridge_attestation::NIUMETA_POP_MESSAGE_PREFIX_V1`).

extern crate alloc;

use alloc::vec::Vec;
use blst::min_pk::{AggregatePublicKey, PublicKey, Signature};

/// NiuMeta BLS12-381 domain separation tag for block consensus signatures.
/// Must be identical to the tag used by the NiuMeta consensus layer.
const BLS_DST: &[u8] = b"NIUMETA_CHAIN_20260415_BLS_SIG_PROTOCOL_V1";

/// BLS12-381 DST for G2 bridge witness attestation signatures (§1.3 path (a)).
///
/// **Must be distinct** from `BLS_DST` — prevents consensus signatures from being
/// replayed as bridge witness attestations and vice versa.
/// Must match `mc-crypto::BRIDGE_WITNESS_BLS_DST_V3` byte-for-byte.
pub(crate) const BRIDGE_WITNESS_DST: &[u8] = b"NIUMETA_BRIDGE_WITNESS_V3_20260415_BLS_SIG";

/// Proof-of-Possession message prefix.
/// Concatenated with `principal_id` (32 bytes) to form the PoP plaintext.
///
/// Together with [`BLS_DST`], this is the **sole** PoP domain-separation mechanism
/// (shared DST + distinct message prefix). Do not remove or rename without a network-wide
/// PoP re-sign + Guest ELF / vkey train.
const POP_MESSAGE_PREFIX: &[u8] = b"NIUMETA_POP_V1";

/// IETF BLS compressed-point infinity flag (bit 6 of the first byte).
#[inline]
fn compressed_point_is_infinity(first_byte: u8) -> bool {
    (first_byte & 0x40) != 0
}

/// Assert that the committee public keys are **strictly ascending** (lexicographic
/// byte order) and therefore also unique.
///
/// This canonical ordering makes `compute_committee_root` deterministic and
/// prevents an attacker from submitting a permuted key set with the same root.
///
/// # Panics
/// Panics if any key at index `i` is ≥ the key at index `i+1`.
pub fn assert_committee_keys_canonical(keys: &[[u8; 48]]) {
    for i in 1..keys.len() {
        assert!(
            keys[i - 1] < keys[i],
            "Committee public keys must be strictly ascending and unique (violation at index {})",
            i
        );
    }
}

/// A newtype wrapper for a committee public-key vector that has been verified to be
/// **strictly ascending and deduplicated** (G1 lexicographic byte order).
///
/// The only way to construct this type is through [`CanonicalCommitteeKeys::new`], which
/// calls [`assert_committee_keys_canonical`] internally.  This makes it impossible for
/// callers to skip the canonical check when computing the committee root (constraint 1d /
/// §2.9.2): "Callers MUST NOT manually maintain canonical→root ordering; the canonical
/// assertion is internalised in construction".
///
/// Invariant: `self.0` is always strictly ascending and deduplicated.
pub struct CanonicalCommitteeKeys(Vec<[u8; 48]>);

impl CanonicalCommitteeKeys {
    /// Construct from a key vector, asserting canonical ordering.
    ///
    /// # Panics
    /// Panics (inside the zkVM) if `keys` is not strictly ascending and deduplicated.
    pub fn new(keys: Vec<[u8; 48]>) -> Self {
        assert_committee_keys_canonical(&keys);
        Self(keys)
    }

    /// Access the underlying key slice.
    #[inline]
    pub fn as_slice(&self) -> &[[u8; 48]] {
        &self.0
    }

    /// Returns the number of keys.
    #[inline]
    pub fn len(&self) -> usize {
        self.0.len()
    }

    /// Returns `true` if the key set is empty.
    #[inline]
    pub fn is_empty(&self) -> bool {
        self.0.is_empty()
    }
}

/// Count the number of set bits in the 33-byte signer bitfield.
pub fn popcount(bitfield: &[u8; 33]) -> u32 {
    bitfield.iter().map(|b| b.count_ones()).sum()
}

/// Verify that `signer_keys` exactly matches the subset of `full_committee`
/// indicated by `bitfield`.
///
/// The check guarantees that the aggregate public key is formed from precisely
/// the set of signers declared in `bitfield`, preventing key-substitution attacks.
///
/// # Panics
/// Panics if the subset does not match or counts disagree.
pub fn verify_signers_subset(
    bitfield: &[u8; 33],
    full_committee: &[[u8; 48]],
    signer_keys: &[[u8; 48]],
) {
    let mut expected: Vec<[u8; 48]> = Vec::new();
    for (idx, key) in full_committee.iter().enumerate() {
        let byte_idx = idx / 8;
        let bit_idx = idx % 8;
        if bitfield[byte_idx] & (1 << bit_idx) != 0 {
            expected.push(*key);
        }
    }
    assert_eq!(
        expected.len(),
        signer_keys.len(),
        "Signer count from bitfield ({}) does not match provided signer_keys ({})",
        expected.len(),
        signer_keys.len()
    );
    for (e, a) in expected.iter().zip(signer_keys.iter()) {
        assert_eq!(
            e, a,
            "Signer key does not match the corresponding bitfield entry"
        );
    }
}

/// Verify all 129 committee members hold valid Proofs of Possession (PoP).
///
/// PoP plaintext: `POP_MESSAGE_PREFIX || principal_id` (14 + 32 = 46 bytes).
/// This binding ties each BLS public key to a specific on-chain identity,
/// providing defense against rogue-key attacks.
///
/// # Panics
/// Panics if any PoP signature is invalid.
pub fn verify_committee_pop_proofs(
    full_committee: &[[u8; 48]],
    principal_ids: &[[u8; 32]],
    pop_proofs: &[[u8; 96]],
) {
    assert_eq!(
        full_committee.len(),
        principal_ids.len(),
        "Committee key count does not match principal_id count"
    );
    assert_eq!(
        full_committee.len(),
        pop_proofs.len(),
        "Committee key count does not match PoP proof count"
    );
    for (idx, ((key_bytes, principal_id), pop_bytes)) in full_committee
        .iter()
        .zip(principal_ids.iter())
        .zip(pop_proofs.iter())
        .enumerate()
    {
        assert!(
            !compressed_point_is_infinity(key_bytes[0]),
            "PoP: G1 public key is the point at infinity at index {} (rejected)",
            idx
        );
        assert!(
            !compressed_point_is_infinity(pop_bytes[0]),
            "PoP: G2 signature is the point at infinity at index {} (rejected)",
            idx
        );
        let pk = PublicKey::from_bytes(key_bytes)
            .unwrap_or_else(|_| panic!("Failed to parse committee public key at index {}", idx));
        let pop = Signature::from_bytes(pop_bytes)
            .unwrap_or_else(|_| panic!("Failed to parse PoP signature at index {}", idx));
        let mut msg = Vec::with_capacity(POP_MESSAGE_PREFIX.len() + 32);
        msg.extend_from_slice(POP_MESSAGE_PREFIX);
        msg.extend_from_slice(principal_id);
        // Message-prefix domain separation (shared BLS_DST with consensus; see module docs).
        debug_assert!(msg.starts_with(POP_MESSAGE_PREFIX));
        let result = pop.verify(true, msg.as_slice(), BLS_DST, &[], &pk, true);
        assert!(
            result == blst::BLST_ERROR::BLST_SUCCESS,
            "PoP verification failed for committee member at index {}",
            idx
        );
    }
}

/// §A2 #2: G1 public-key deserialization (**skips** subgroup validation).
///
/// Wraps `blst::min_pk::PublicKey::uncompress` (underlying `blst_p1_uncompress` →
/// `blst_p1_to_affine` FFI); validates compressed encoding / on-curve only — **does not**
/// call `pk_in_group`.
///
/// **Security precondition**: `R₀` bootstrap or rotation P0 append has already closed
/// member-key validity (§A2 #2).
///
/// Point-at-infinity is still rejected (not part of the subgroup-skip optimization).
pub fn deserialize_pk_skip_subgroup(pk_bytes: &[u8; 48]) -> PublicKey {
    assert!(
        !compressed_point_is_infinity(pk_bytes[0]),
        "deserialize_pk_skip_subgroup: G1 public key is the point at infinity (rejected)"
    );
    PublicKey::uncompress(pk_bytes.as_slice()).unwrap_or_else(|e| {
        panic!(
            "deserialize_pk_skip_subgroup: invalid compressed G1 key (0x{:02x}…): {:?}",
            pk_bytes[0], e
        );
    })
}

fn parse_signer_pks_skip_subgroup(signer_keys: &[[u8; 48]]) -> Vec<PublicKey> {
    signer_keys
        .iter()
        .map(deserialize_pk_skip_subgroup)
        .collect()
}

/// §A2-pre: legacy path — batch `PublicKey::from_bytes` (subgroup cost deferred to later `aggregate(true)`).
pub fn bench_legacy_parse_signer_pks(signer_keys: &[[u8; 48]]) -> Vec<PublicKey> {
    signer_keys
        .iter()
        .map(|bytes| {
            PublicKey::from_bytes(bytes.as_slice())
                .unwrap_or_else(|_| panic!("bench_legacy_parse_signer_pks: invalid pk encoding"))
        })
        .collect()
}

/// §A2-pre / §A2 #2: batch `deserialize_pk_skip_subgroup`.
pub fn bench_parse_signer_pks_skip_subgroup(signer_keys: &[[u8; 48]]) -> Vec<PublicKey> {
    parse_signer_pks_skip_subgroup(signer_keys)
}

/// §A2-pre: `AggregatePublicKey::aggregate` breakdown (`pk_validate` true/false).
pub fn bench_aggregate_signer_pks(pks: &[PublicKey], pk_validate: bool) -> PublicKey {
    let refs: Vec<&PublicKey> = pks.iter().collect();
    AggregatePublicKey::aggregate(&refs, pk_validate)
        .unwrap_or_else(|e| {
            panic!(
                "bench_aggregate_signer_pks(pk_validate={pk_validate}): {:?}",
                e
            )
        })
        .to_public_key()
}

/// §A2-pre: `signature.verify(sig_groupcheck=true, …)` breakdown (**do not change** `sig_groupcheck`).
pub fn bench_verify_aggregate_signature(
    agg_pk: &PublicKey,
    msg: &[u8; 32],
    signature_bytes: &[u8; 96],
    dst: &[u8],
) {
    let signature = Signature::from_bytes(signature_bytes).expect("bench: invalid signature bytes");
    let result = signature.verify(true, msg, dst, &[], agg_pk, true);
    assert!(
        result == blst::BLST_ERROR::BLST_SUCCESS,
        "bench_verify_aggregate_signature failed"
    );
}

/// Verify a G2 bridge witness BLS aggregate signature using `BRIDGE_WITNESS_DST`.
///
/// Semantically identical to [`verify_bls_aggregate_signature`] except the DST is
/// `BRIDGE_WITNESS_DST` — the signature was produced by the epoch-K frozen Signing
/// committee, not the Tick Active consensus committee.
///
/// # Panics
/// Panics if the signature is invalid or any key/signature byte-sequence is malformed.
pub fn verify_bridge_witness_signature(
    signer_keys: &[[u8; 48]],
    msg: &[u8; 32],
    signature_bytes: &[u8; 96],
) {
    let pub_keys = parse_signer_pks_skip_subgroup(signer_keys);
    let pub_key_refs: Vec<&PublicKey> = pub_keys.iter().collect();
    let agg_pub_key = AggregatePublicKey::aggregate(&pub_key_refs, false)
        .expect("Failed to compute BLS aggregate public key for bridge witness")
        .to_public_key();
    let signature = Signature::from_bytes(signature_bytes)
        .expect("Failed to parse BLS bridge witness aggregate signature");
    let result = signature.verify(true, msg, BRIDGE_WITNESS_DST, &[], &agg_pub_key, true);
    assert!(
        result == blst::BLST_ERROR::BLST_SUCCESS,
        "Bridge witness BLS aggregate signature verification failed"
    );
}

/// Verify a BLS aggregate signature over `msg` using the aggregate of `signer_keys`.
///
/// §A2 #2: `deserialize_pk_skip_subgroup` + `aggregate(..., false)` — skips G1 subgroup;
/// `signature.verify(sig_groupcheck=true, …)` **retains** G2 signature-point subgroup checks.
///
/// # Panics
/// Panics if the signature is invalid or any key/signature byte-sequence is malformed.
pub fn verify_bls_aggregate_signature(
    signer_keys: &[[u8; 48]],
    msg: &[u8; 32],
    signature_bytes: &[u8; 96],
) {
    let pub_keys = parse_signer_pks_skip_subgroup(signer_keys);
    let pub_key_refs: Vec<&PublicKey> = pub_keys.iter().collect();
    let agg_pub_key = AggregatePublicKey::aggregate(&pub_key_refs, false)
        .expect("Failed to compute BLS aggregate public key")
        .to_public_key();
    let signature =
        Signature::from_bytes(signature_bytes).expect("Failed to parse BLS aggregate signature");
    let result = signature.verify(true, msg, BLS_DST, &[], &agg_pub_key, true);
    assert!(
        result == blst::BLST_ERROR::BLST_SUCCESS,
        "BLS aggregate signature verification failed"
    );
}
