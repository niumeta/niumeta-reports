//! # niumeta-zk-types
//!
//! Minimal, sanitized cross-chain data structure definitions used by the four
//! NiuMeta SP1 ZK guest programs:
//!
//! | Program | Leaf type | Verifier contract |
//! |---------|-----------|-------------------|
//! | `withdrawal`           | [`WithdrawalEventLeaf`]    | `NiuMetaWithdrawalVerifier` |
//! | `withdrawal-rotation`  | [`WithdrawalRotationLeaf`] | `NiuMetaWithdrawalVerifier` |
//! | `governance`           | [`GovernanceProposalLeaf`] | `NiuMetaStateVerifier`      |
//! | `governance-rotation`  | [`GovernanceRotationLeaf`] | `NiuMetaStateVerifier`      |
//!
//! ## Design constraints
//!
//! * `no_std` — usable inside SP1 RISC-V zkVM without any OS or libc dependency.
//! * Zero external crate dependencies.
//! * Contains only the minimal fields required by ZK verification; all host-side
//!   operational metadata has been deliberately omitted.
//!
//! ## Sanity-check checklist for auditors
//!
//! - [ ] No internal system identifiers (routing zones, shard queues, etc.).
//! - [ ] Leaf canonical encoding lengths match the corresponding `*_DATA_LEN` constants
//!   declared in each guest `programs/*/src/main.rs`.
//! - [ ] All field orderings match the on-chain Solidity ABI layout documented in
//!   `NiuMetaWithdrawalVerifier.sol` and `NiuMetaStateVerifier.sol`.

#![no_std]

extern crate alloc;

use alloc::vec::Vec;

// ─────────────────────────────────────────────────────────────────────────────
// Shared structures (used by all four circuits)
// ─────────────────────────────────────────────────────────────────────────────

/// NiuMeta consensus block header (private witness, deserialized from SP1 stdin).
///
/// Field `aggregate_signature` is the 96-byte BLS G2 aggregate signature over the
/// **broadcast commit snapshot** digest (commitment subset §9.9; includes `kyc_status_root`; excludes `aggregate_signature` itself).
pub struct BlockHeader {
    pub height: u64,
    pub parent_hash: [u8; 32],
    pub state_root: [u8; 32],
    pub transactions_root: [u8; 32],
    pub timestamp: u64,
    pub shard_id: u8,
    /// Cross-shard receipts root (commitment-subset field)
    pub cross_shard_receipts_root: [u8; 32],
    /// Cross-shard claims root (commitment-subset field)
    pub cross_shard_claims_root: [u8; 32],
    pub validator_set_id: u64,
    pub members_root: [u8; 32],
    pub shard_ring_version: u32,
    /// Block-header extension `KycStatusRoot` mirror; all-zero when extension absent
    pub kyc_status_root: [u8; 32],
    /// **BE-001 M4**: block-header extension `BurnEgressRoot` mirror; all-zero when absent; withdrawal Merkle anchor
    pub burn_egress_root: [u8; 32],
    /// DePIN §3.2.2: block-header extension `DepinLegacyLockRoot` mirror; all-zero when absent
    pub depin_legacy_lock_root: [u8; 32],
    /// ADR-S4-05 / D16: block-header extension `PendingLockRoot`; all-zero when absent
    pub pending_lock_root: [u8; 32],
    /// ADR-S4-05 / D15: block-header extension `RosterCommitRoot`; all-zero when absent
    pub roster_commit_root: [u8; 32],
    /// §3.1.3a: block-header extension `ReplicaRingCommitment.replica_ring_root`; all-zero when absent
    pub replica_ring_root: [u8; 32],
    /// §3.1.3a: `replica_ring_epoch`; 0 when absent
    pub replica_ring_epoch: u64,
    /// §3.1.3a: `leaf_count`; 0 when absent
    pub replica_ring_leaf_count: u32,
    /// ADR WP-2: block-header `constitution_hash` (constitution root); included in BLS preimage
    pub constitution_hash: [u8; 32],
    pub aggregate_signature: [u8; 96],
}

/// Compact aggregated consensus proof (145 bytes on the wire).
///
/// The 16-byte `_reserved` field in the wire format is validated to be all-zero
/// in `niumeta-zk-crypto::io::read_consensus_proof` and is **not** stored here
/// to prevent accidental use creating covert channels (L-04 audit fix).
pub struct AggregatedConsensusProof {
    /// 96-byte BLS G2 aggregate signature.
    pub signature: [u8; 96],
    /// 33-byte bitfield: bit `i` set ↔ committee member `i` signed.
    /// Bits 129-263 (bytes 17-32 and high 7 bits of byte 16) must be zero.
    pub signers_bitfield: [u8; 33],
}

/// A single node in a Merkle inclusion proof.
pub struct MerkleNode {
    /// Hash of the sibling node.
    pub sibling: [u8; 32],
    /// `true`  → current hash is the *left* child (sibling is on the right).
    /// `false` → current hash is the *right* child (sibling is on the left).
    pub is_left: bool,
}

/// Merkle state inclusion proof (`state_root` → leaf).
///
/// The `state_root` is taken directly from [`BlockHeader::state_root`], never
/// passed as a separate witness field, preventing a class of Merkle-root forgery
/// attacks.
pub struct StateProof {
    /// Merkle sibling nodes from the leaf up to (but not including) `state_root`.
    /// May be empty for the governance circuit (single-leaf-tree assumption).
    pub proof_path: Vec<MerkleNode>,
    /// Raw canonical encoding of the leaf data (must match the expected length).
    pub leaf_data: Vec<u8>,
}

// ─────────────────────────────────────────────────────────────────────────────
// Withdrawal circuit
// ─────────────────────────────────────────────────────────────────────────────

/// Burn-egress event leaf node (circuit: `withdrawal` / `burn-egress`).
///
/// Represents a TSI Burn ⑥ operation that has completed all seven protocol steps:
/// `⓪→①→②③④→⑤ durable_head_sealed` → `pending_egress` → `egress_outbox_state == Broadcasting`.
/// Only after this state is the Prover service permitted to queue the leaf for ZK proving.
///
/// Canonical wire encoding — **69 bytes** (LE unless otherwise noted; H-1 O8 deadline):
/// ```text
/// egress_outbox_id (32) | target_evm (20) | amount_usdc6 (8 LE)
/// | durable_head_sealed (1) | withdraw_not_after (8 LE)
/// ```
///
/// ## Field semantics
///
/// | Field | Source | Seven-step alignment |
/// |-------|--------|----------------------|
/// | `egress_outbox_id` | `Blake3("NiuMeta_BridgeEgress_v1" \|\| intent_id \|\| ext_chain_id)` §3.4 A.3 | Anti-replay key on Arbitrum; replaces `native_event_hash` (§3.6) |
/// | `target_evm` | Burn intent recipient | Unchanged |
/// | `amount_usdc6` | `pending_egress` net of fee (G-BRIDGE-65) | Unchanged |
/// | `durable_head_sealed` | TSI L1 ⑤ gate passed | Replaces `finalized`; stricter: L2 finality alone is insufficient |
///
/// ## Upgrade note (circuit version bump)
///
/// Changing the leaf identifier from `native_event_hash` → `egress_outbox_id` and the
/// termination condition from `finalized` → `durable_head_sealed` requires a new circuit ELF,
/// a new `programVKey`, and a `updateProgramVKey()` governance action on `NiuMetaWithdrawalVerifier`.
/// Use the existing A-2 dual-VKey transition window to drain in-flight old-format proofs.
pub struct WithdrawalEventLeaf {
    /// `Blake3("NiuMeta_BridgeEgress_v1" || intent_id || ext_chain_id)` — the outbox-level
    /// anti-replay key consumed by `Atm.withdraw()` / `IVaultRegistry.registerWithdrawal()`.
    /// MUST NOT contain `relayer_principal` (§3.4 A.3 stability invariant).
    pub egress_outbox_id: [u8; 32],
    /// EVM address that will receive the USDC token on Arbitrum.
    pub target_evm: [u8; 20],
    /// USDC amount in micro-USDC (6 decimal places), net of bridge fee.
    pub amount_usdc6: u64,
    /// Must be `true`; the circuit asserts this before committing public values.
    /// Semantically: TSI L1 has executed step ⑤ (`durable_head_sealed`) and
    /// `egress_outbox_state` has transitioned to `Broadcasting`.
    pub durable_head_sealed: bool,
    /// Arbitrum `block.timestamp` hard upper bound (ADR O8-001); Merkle-committed (H-1).
    pub withdraw_not_after: u64,
}

// ─────────────────────────────────────────────────────────────────────────────
// Withdrawal-rotation circuit
// ─────────────────────────────────────────────────────────────────────────────

/// Withdrawal committee rotation leaf node (circuit: `withdrawal-rotation`).
///
/// Canonical wire encoding — **93 bytes** (LE unless otherwise noted):
/// ```text
/// rotation_id (32) | target_evm (20) | new_root (32) | approved (1) | finalized_height (8 LE)
/// ```
pub struct WithdrawalRotationLeaf {
    /// Globally unique rotation event identifier (non-zero).
    pub rotation_id: [u8; 32],
    /// GovernanceExecutor address on Arbitrum receiving the `updateCommitteeRoot` call.
    /// On-chain binding is enforced by `NiuMetaWithdrawalVerifier.updateCommitteeRoot()`.
    pub target_evm: [u8; 20],
    /// New committee public-key-set root (non-zero).
    pub new_root: [u8; 32],
    /// Must be `true`.
    pub approved: bool,
    /// Block height at which this rotation was finalized on the native chain.
    pub finalized_height: u64,
}

// ─────────────────────────────────────────────────────────────────────────────
// Governance circuit
// ─────────────────────────────────────────────────────────────────────────────

/// Governance proposal leaf node (circuit: `governance`).
///
/// Canonical wire encoding — **49 bytes** (LE unless otherwise noted):
/// ```text
/// proposal_id (8 LE) | call_data_hash (32) | passed (1) | finalized_height (8 LE)
/// ```
pub struct GovernanceProposalLeaf {
    /// Proposal identifier (non-zero; matches `NiuMetaStateVerifier.verify` requirement).
    pub proposal_id: u64,
    /// `keccak256(call_data)` — tamper-evident binding to the raw governance payload.
    pub call_data_hash: [u8; 32],
    /// Must be `true`.
    pub passed: bool,
    /// Block height at which the proposal was finalized.
    pub finalized_height: u64,
}

// ─────────────────────────────────────────────────────────────────────────────
// G2 Bridge witness attestation (WITNESS_VERSION = 0x03, Phase 1)
// ─────────────────────────────────────────────────────────────────────────────

/// Independent bridge witness attestation signed by the **epoch-K frozen Signing committee**
/// (not the Tick Active committee).
///
/// This type replaces [`AggregatedConsensusProof`] in the withdrawal circuit v3
/// (`WITNESS_VERSION = 0x03`) to decouple bridge signing from active consensus
/// (§1.3 path (a) — physical decoupling of the bridge witness committee).
///
/// Wire format for SP1 stdin (fields 9–12 in withdrawal-v3):
/// ```text
/// signature:       [u8; 96]   BLS G2 aggregate, BRIDGE_WITNESS_DST
/// signers_bitfield:[u8; 33]   bit i set ↔ epoch-K Signing committee member i signed
/// epoch_index:     u64        Signing committee epoch K (from committee_store @ K)
/// _reserved:       [u8; 16]   all zero (future-proof)
/// ```
///
/// ## Domain separation
/// Bridge witness signatures use a distinct BLS DST
/// (`NIUMETA_BRIDGE_WITNESS_V3_20260415_BLS_SIG`) from the block consensus DST
/// (`NIUMETA_CHAIN_20260415_BLS_SIG_PROTOCOL_V1`) — preventing consensus proofs
/// from being replayed as bridge attestations or vice versa.
pub struct ZkBridgeAttestation {
    /// 96-byte BLS G2 aggregate signature using `BRIDGE_WITNESS_DST`.
    /// Signed by the epoch-K frozen Signing committee (distinct from Tick Active consensus sig).
    pub signature: [u8; 96],
    /// 33-byte bitfield: bit `i` set ↔ epoch-K Signing committee member `i` signed.
    /// Bits 129–263 (bytes 17–32 and high 7 bits of byte 16) must be zero.
    pub signers_bitfield: [u8; 33],
    /// Signing committee epoch index K (`signing_committee_epoch` from `committee_store @ K`).
    pub epoch_index: u64,
}

// ─────────────────────────────────────────────────────────────────────────────
// Governance-rotation circuit
// ─────────────────────────────────────────────────────────────────────────────

/// Governance committee rotation leaf node (circuit: `governance-rotation`).
///
/// Canonical wire encoding — **81 bytes** (LE unless otherwise noted):
/// ```text
/// rotation_id (32) | new_root (32) | proposal_id (8 LE) | approved (1) | finalized_height (8 LE)
/// ```
///
/// Note: leaf-key prefix is `NiuMeta_GovernanceRotation_v1` — distinct from
/// `NiuMeta_GovProposal_v1` (governance) and `NiuMeta_CommitteeRotation_v1`
/// (withdrawal-rotation) to prevent cross-circuit leaf collisions.
pub struct GovernanceRotationLeaf {
    /// Globally unique rotation event identifier (non-zero).
    pub rotation_id: [u8; 32],
    /// New committee public-key-set root (non-zero).
    pub new_root: [u8; 32],
    /// Matches `GovernancePublicValues.proposal_id` on-chain (non-zero).
    pub proposal_id: u64,
    /// Must be `true`.
    pub approved: bool,
    /// Block height at which this rotation was finalized.
    /// `public_values.block_height` is set to this value (NEW-H-1 fix).
    pub finalized_height: u64,
}
