//! Blake3-based hashing for NiuMeta ZK circuits.
//!
//! ## Domain separation scheme
//!
//! Every hashing operation uses a 1-byte domain-separation tag as the first
//! byte of the hash input:
//!
//! | Constant | Value | Usage |
//! |----------|-------|-------|
//! `HASH_DOMAIN_BLOCK_HEADER` | `0x10` | Block-header digest (BLS signing message) |
//! `HASH_DOMAIN_MERKLE_LEAF`  | `0x00` | Leaf nodes in the state Merkle tree |
//! `HASH_DOMAIN_MERKLE_NODE`  | `0x01` | Internal nodes in the state Merkle tree |

use niumeta_zk_types::BlockHeader;

pub const HASH_DOMAIN_BLOCK_HEADER: u8 = 0x10;
pub const HASH_DOMAIN_MERKLE_LEAF: u8 = 0x00;
pub const HASH_DOMAIN_MERKLE_NODE: u8 = 0x01;
/// Domain tag for the G2 bridge witness attestation message (separate from block header).
pub const HASH_DOMAIN_BRIDGE_WITNESS: u8 = 0x11;

/// BLS signing context — consistent with the NiuMeta consensus layer.
pub const SIGNING_CONTEXT: &[u8] = b"NiuMeta_Sovereign_BlockAttestation_v1";

/// Broadcast commit snapshot domain (matches `mc_primitives::BroadcastCommitSnapshot::SIGNING_DOMAIN`)
pub const BCAST_COMMIT_DOMAIN: &[u8] = b"NiuMeta_BcastCommit_v2";

/// Option C v3 domain (matches `BroadcastCommitSnapshot::SIGNING_DOMAIN_V3`).
/// v3 preimage = v2 layout + 32B `prev_commit_digest` tail (439 → 471 bytes).
pub const BCAST_COMMIT_DOMAIN_V3: &[u8] = b"NiuMeta_BcastCommit_v3";

/// Signing context for the G2 bridge witness attestation (§1.3 path (a)).
/// Distinct from `SIGNING_CONTEXT` to prevent cross-signing attacks.
pub const BRIDGE_WITNESS_SIGNING_CONTEXT_V3: &[u8] = b"NiuMeta_BridgeWitness_v3";

/// Governance block witness signing context (`BridgeWitnessPurpose::Governance`).
/// Must match `mc-crypto::GOVERNANCE_WITNESS_SIGNING_CONTEXT_V1`.
pub const GOVERNANCE_WITNESS_SIGNING_CONTEXT_V1: &[u8] = b"NiuMeta_GovernanceBlockWitness_v1";

/// Core attestation (excludes KYC; fills commitment-subset `block_hash` slot)
fn core_attestation(header: &BlockHeader, network_id: &[u8]) -> [u8; 32] {
    let mut data = alloc::vec![];
    data.push(HASH_DOMAIN_BLOCK_HEADER);
    data.extend_from_slice(network_id);
    data.extend_from_slice(SIGNING_CONTEXT);
    data.extend_from_slice(&header.parent_hash);
    data.extend_from_slice(&header.state_root);
    data.extend_from_slice(&header.transactions_root);
    data.extend_from_slice(&header.timestamp.to_le_bytes());
    data.extend_from_slice(&header.height.to_le_bytes());
    data.push(header.shard_id);
    *blake3::hash(&data).as_bytes()
}

/// Compute the Blake3 digest used as the BLS signing message (commitment subset §9.9).
///
/// = `Blake3(BCAST_COMMIT_DOMAIN ‖ shard ‖ height ‖ H_core ‖ state ‖ receipts ‖ claims
///          ‖ validator_set_id ‖ members_root ‖ shard_ring_version ‖ kyc_status_root
///          ‖ burn_egress_root ‖ depin_legacy_lock_root ‖ pending_lock_root ‖ roster_commit_root
///          ‖ replica_ring_root ‖ replica_ring_epoch ‖ replica_ring_leaf_count
///          ‖ constitution_hash)`
///
/// Byte-for-byte identical to `mc_primitives::BroadcastCommitSnapshot::signing_message`.
/// Preimage capacity = DOMAIN(22) + 417 = **439** bytes (v1 was 407; WP-2 +32 constitution root).
pub fn hash_block_header(header: &BlockHeader, network_id: &[u8]) -> [u8; 32] {
    hash_block_header_with_domain(header, network_id, BCAST_COMMIT_DOMAIN, None)
}

/// Option C **v3** BLS signing digest (`prev_commit` model, migration WS-B).
///
/// = v2 layout under [`BCAST_COMMIT_DOMAIN_V3`] with a 32-byte `prev_commit_digest`
/// tail (`Blake3(PrevCommit extension value bytes)` of the header's `0x0053`
/// extension; the digest is supplied by the caller because the public ZK
/// `BlockHeader` wire type is frozen — same parameter-passing rule as the
/// consensus-side `BroadcastCommitSnapshot::signing_message_v3`).
///
/// Byte-for-byte identical to `BroadcastCommitSnapshot::signing_message_v3`.
/// Version selection is height-based on the consensus side
/// (`preimage_version_at`); Guests are told which formula applies via the
/// segment they prove (activation height is a chain parameter).
pub fn hash_block_header_v3(
    header: &BlockHeader,
    network_id: &[u8],
    prev_commit_digest: &[u8; 32],
) -> [u8; 32] {
    hash_block_header_with_domain(
        header,
        network_id,
        BCAST_COMMIT_DOMAIN_V3,
        Some(prev_commit_digest),
    )
}

fn hash_block_header_with_domain(
    header: &BlockHeader,
    network_id: &[u8],
    domain: &[u8],
    prev_commit_digest: Option<&[u8; 32]>,
) -> [u8; 32] {
    let core = core_attestation(header, network_id);
    let mut data = alloc::vec![];
    data.extend_from_slice(domain);
    data.push(header.shard_id);
    data.extend_from_slice(&header.height.to_le_bytes());
    data.extend_from_slice(&core);
    data.extend_from_slice(&header.state_root);
    data.extend_from_slice(&header.cross_shard_receipts_root);
    data.extend_from_slice(&header.cross_shard_claims_root);
    data.extend_from_slice(&header.validator_set_id.to_le_bytes());
    data.extend_from_slice(&header.members_root);
    data.extend_from_slice(&header.shard_ring_version.to_le_bytes());
    data.extend_from_slice(&header.kyc_status_root);
    data.extend_from_slice(&header.burn_egress_root);
    data.extend_from_slice(&header.depin_legacy_lock_root);
    data.extend_from_slice(&header.pending_lock_root);
    data.extend_from_slice(&header.roster_commit_root);
    data.extend_from_slice(&header.replica_ring_root);
    data.extend_from_slice(&header.replica_ring_epoch.to_le_bytes());
    data.extend_from_slice(&header.replica_ring_leaf_count.to_le_bytes());
    data.extend_from_slice(&header.constitution_hash);
    if let Some(digest) = prev_commit_digest {
        data.extend_from_slice(digest);
    }
    *blake3::hash(&data).as_bytes()
}

/// Compute the Blake3 message digest for the G2 bridge witness attestation (§1.3 path (a)).
///
/// This is the message signed by the **epoch-K frozen Signing committee** (not the Tick Active
/// consensus committee). Signing uses `BRIDGE_WITNESS_DST` in [`crate::bls`].
///
/// The message covers the fields needed by the Arbitrum verifier:
/// - `state_root`       — legacy field retained for wire-layout compatibility; the withdrawal
///   circuit's Merkle inclusion no longer verifies against it (see `burn_egress_root` below)
/// - `height`           — block height for the `inflightWindowPolicy` check
/// - `shard_id`         — home shard for per-shard `committeeRootValid` routing
/// - `epoch_index`      — epoch K that identifies the frozen Signing committee
/// - `network_id`       — prevents cross-network replay
/// - `burn_egress_root` — **BE-001 M4**: dedicated burn-egress Merkle anchor
///   (`BlockHeaderExtensionId::BurnEgressRoot`); binding it into the BLS-signed message is what
///   makes the Guest's switch from `state_root` to `burn_egress_root` for Merkle inclusion sound —
///   a Prover cannot substitute an unsigned/forged root without invalidating the signature
///
/// **Must be byte-for-byte identical** to `mc-crypto::compute_bridge_attestation_message`
/// (machine-verified by the parity regression test in `mc-crypto`).
///
/// Input format:
/// ```text
/// HASH_DOMAIN_BRIDGE_WITNESS (1)
/// || network_id (variable)
/// || BRIDGE_WITNESS_SIGNING_CONTEXT_V3 (variable)
/// || state_root (32)
/// || height (8 LE)
/// || shard_id (1)
/// || epoch_index (8 LE)
/// || burn_egress_root (32)
/// ```
pub fn hash_bridge_attestation_message(
    header: &BlockHeader,
    epoch_index: u64,
    network_id: &[u8],
) -> [u8; 32] {
    let mut data = alloc::vec![];
    data.push(HASH_DOMAIN_BRIDGE_WITNESS);
    data.extend_from_slice(network_id);
    data.extend_from_slice(BRIDGE_WITNESS_SIGNING_CONTEXT_V3);
    data.extend_from_slice(&header.state_root);
    data.extend_from_slice(&header.height.to_le_bytes());
    data.push(header.shard_id);
    data.extend_from_slice(&epoch_index.to_le_bytes());
    data.extend_from_slice(&header.burn_egress_root);
    *blake3::hash(&data).as_bytes()
}

/// Compute the Blake3 message digest for a **governance** block witness attestation.
///
/// Same wire layout as [`hash_bridge_attestation_message`] but uses
/// [`GOVERNANCE_WITNESS_SIGNING_CONTEXT_V1`] and zero-pads `burn_egress_root`
/// (no burn-egress Merkle anchor for governance / governance-rotation circuits).
///
/// **Must be byte-for-byte identical** to `mc-crypto::compute_governance_attestation_message_from_header`
/// parity inputs.
pub fn hash_governance_attestation_message(
    header: &BlockHeader,
    epoch_index: u64,
    network_id: &[u8],
) -> [u8; 32] {
    let mut data = alloc::vec![];
    data.push(HASH_DOMAIN_BRIDGE_WITNESS);
    data.extend_from_slice(network_id);
    data.extend_from_slice(GOVERNANCE_WITNESS_SIGNING_CONTEXT_V1);
    data.extend_from_slice(&header.state_root);
    data.extend_from_slice(&header.height.to_le_bytes());
    data.push(header.shard_id);
    data.extend_from_slice(&epoch_index.to_le_bytes());
    data.extend_from_slice(&[0u8; 32]);
    *blake3::hash(&data).as_bytes()
}

/// Compute `blake3(concat(sorted_pubkeys))` as the committee root.
///
/// The caller must ensure `keys` is already **strictly ascending and deduplicated**
/// (enforced by [`crate::bls::assert_committee_keys_canonical`] before this call).
pub fn compute_committee_root(keys: &[[u8; 48]]) -> [u8; 32] {
    let flat: alloc::vec::Vec<u8> = keys.iter().flat_map(|k| k.iter().copied()).collect();
    *blake3::hash(&flat).as_bytes()
}

/// Compute the Merkle-leaf key for a burn-egress leaf:
/// `blake3("NiuMeta_BurnEgress_v1" || egress_outbox_id)`.
///
/// The prefix `"NiuMeta_BurnEgress_v1"` replaces `"NiuMeta_Withdrawal_v1"` to align
/// the state-tree key with the seven-step `egress_outbox_id` identifier (§3.4 A.3).
/// TSI MUST store burn-egress leaves under this key after `durable_head_sealed` (⑤).
pub fn compute_burn_egress_leaf_key(egress_outbox_id: &[u8; 32]) -> [u8; 32] {
    let mut h = blake3::Hasher::new();
    h.update(b"NiuMeta_BurnEgress_v1");
    h.update(egress_outbox_id);
    *h.finalize().as_bytes()
}

/// Compute the Merkle-leaf key for a withdrawal-rotation leaf:
/// `blake3("NiuMeta_CommitteeRotation_v1" || rotation_id)`.
pub fn compute_withdrawal_rotation_leaf_key(rotation_id: &[u8; 32]) -> [u8; 32] {
    let mut h = blake3::Hasher::new();
    h.update(b"NiuMeta_CommitteeRotation_v1");
    h.update(rotation_id);
    *h.finalize().as_bytes()
}

/// Compute the Merkle-leaf key for a governance proposal leaf:
/// `blake3("NiuMeta_GovProposal_v1" || proposal_id_le8)`.
pub fn compute_governance_proposal_leaf_key(proposal_id: u64) -> [u8; 32] {
    let mut h = blake3::Hasher::new();
    h.update(b"NiuMeta_GovProposal_v1");
    h.update(&proposal_id.to_le_bytes());
    *h.finalize().as_bytes()
}

/// Compute the Merkle-leaf key for a governance-rotation leaf:
/// `blake3("NiuMeta_GovernanceRotation_v1" || rotation_id)`.
pub fn compute_governance_rotation_leaf_key(rotation_id: &[u8; 32]) -> [u8; 32] {
    let mut h = blake3::Hasher::new();
    h.update(b"NiuMeta_GovernanceRotation_v1");
    h.update(rotation_id);
    *h.finalize().as_bytes()
}

extern crate alloc;

#[cfg(test)]
mod tests {
    use super::*;

    fn sample_header() -> BlockHeader {
        BlockHeader {
            height: 42_000,
            parent_hash: [0xAAu8; 32],
            state_root: [0xBBu8; 32],
            transactions_root: [0xCCu8; 32],
            timestamp: 1_700_000_000,
            shard_id: 3,
            cross_shard_receipts_root: [0u8; 32],
            cross_shard_claims_root: [0u8; 32],
            validator_set_id: 0,
            members_root: [0u8; 32],
            shard_ring_version: 0,
            kyc_status_root: [0u8; 32],
            burn_egress_root: [0u8; 32],
            depin_legacy_lock_root: [0u8; 32],
            pending_lock_root: [0u8; 32],
            roster_commit_root: [0u8; 32],
            replica_ring_root: [0u8; 32],
            replica_ring_epoch: 0,
            replica_ring_leaf_count: 0,
            constitution_hash: [0u8; 32],
            aggregate_signature: [0u8; 96],
        }
    }

    /// **BE-001 M4/M6 CI negative**: `burn_egress_root` MUST be bound into the bridge
    /// attestation message. If it were not, a Prover could reuse a validly-signed message and
    /// substitute a forged `burn_egress_root` when running `verify_merkle_proof` (Step 8 in the
    /// withdrawal Guest), producing a valid proof for an unauthorized/forged Merkle root — i.e.
    /// "expert root ≠ block-header `burn_egress_root`" would silently pass instead of causing the Prover to
    /// be rejected.
    #[test]
    fn hash_bridge_attestation_message_changes_with_burn_egress_root() {
        let mut header = sample_header();
        header.burn_egress_root = [0x01u8; 32];
        let m1 = hash_bridge_attestation_message(&header, 7, b"NiuMeta-mainnet-v1");
        header.burn_egress_root = [0x02u8; 32];
        let m2 = hash_bridge_attestation_message(&header, 7, b"NiuMeta-mainnet-v1");
        assert_ne!(
            m1, m2,
            "changing burn_egress_root must change the BLS-signed attestation message digest"
        );
    }

    /// Option C WS-B: v3 must be domain-separated from v2 and bind the
    /// `prev_commit_digest` tail (the quorum's direct commitment to block N−1).
    #[test]
    fn hash_block_header_v3_domain_separated_and_binds_prev_commit_digest() {
        let header = sample_header();
        let net = b"NiuMeta-mainnet-v1";
        let v2 = hash_block_header(&header, net);
        let v3_zero = hash_block_header_v3(&header, net, &[0u8; 32]);
        assert_ne!(v2, v3_zero, "v2/v3 domains must not collide");
        let v3_real = hash_block_header_v3(&header, net, &[0x53u8; 32]);
        assert_ne!(
            v3_zero, v3_real,
            "changing prev_commit_digest must change the v3 signing digest"
        );
    }

    #[test]
    fn hash_bridge_attestation_message_stable_for_same_inputs() {
        let mut header = sample_header();
        header.burn_egress_root = [0x42u8; 32];
        let m1 = hash_bridge_attestation_message(&header, 7, b"NiuMeta-mainnet-v1");
        let m2 = hash_bridge_attestation_message(&header, 7, b"NiuMeta-mainnet-v1");
        assert_eq!(m1, m2, "hashing must be deterministic");
    }
}
