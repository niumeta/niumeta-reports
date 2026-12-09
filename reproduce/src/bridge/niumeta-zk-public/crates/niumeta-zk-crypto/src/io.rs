//! SP1-stdin deserialization helpers.
//!
//! These functions wrap `sp1_zkvm::io::read_vec()` with exact-length assertions
//! to prevent the Prover from injecting malformed or over-length witness data.
//!
//! ## Wire format (Host → Guest alignment)
//!
//! * `SP1Stdin::write(&val)` on the Host side → `sp1_zkvm::io::read::<T>()` on
//!   the Guest side (bincode framing, type must be `serde::Serialize`).
//! * `SP1Stdin::write_slice(&bytes)` on the Host side → `read_fixed_bytes` /
//!   `read_vec_exact` (raw bytes, no framing).
//!
//! Mixing these modes will corrupt the stdin stream.  The Prover service must
//! follow the order documented in each program's `src/main.rs`.

extern crate alloc;

use alloc::vec::Vec;
use niumeta_zk_types::{
    AggregatedConsensusProof, BlockHeader, MerkleNode, StateProof, ZkBridgeAttestation,
};

// ─────────────────────────────────────────────────────────────────────────────
// Low-level I/O primitives
// ─────────────────────────────────────────────────────────────────────────────

/// Read exactly `N` raw bytes from SP1 stdin.
///
/// # Panics
/// Panics if the slice returned by the zkVM does not have exactly `N` bytes.
pub fn read_fixed_bytes<const N: usize>() -> [u8; N] {
    let v = sp1_zkvm::io::read_vec();
    assert_eq!(
        v.len(),
        N,
        "read_fixed_bytes: expected {} bytes, got {}",
        N,
        v.len()
    );
    let mut out = [0u8; N];
    out.copy_from_slice(&v[..N]);
    out
}

/// Read a variable-length byte slice from SP1 stdin, asserting exact length.
///
/// # Panics
/// Panics if the byte count does not equal `expected_len`.
pub fn read_vec_exact(expected_len: u32) -> Vec<u8> {
    let v = sp1_zkvm::io::read_vec();
    assert_eq!(
        v.len() as u32,
        expected_len,
        "read_vec_exact: expected {} bytes, got {}",
        expected_len,
        v.len()
    );
    v
}

// ─────────────────────────────────────────────────────────────────────────────
// Structured witness deserialization
// ─────────────────────────────────────────────────────────────────────────────

/// Deserialize a [`BlockHeader`] from SP1 stdin (commitment-subset fields + aggregate_signature).
pub fn read_block_header() -> BlockHeader {
    BlockHeader {
        height: sp1_zkvm::io::read(),
        parent_hash: read_fixed_bytes::<32>(),
        state_root: read_fixed_bytes::<32>(),
        transactions_root: read_fixed_bytes::<32>(),
        timestamp: sp1_zkvm::io::read(),
        shard_id: sp1_zkvm::io::read(),
        cross_shard_receipts_root: read_fixed_bytes::<32>(),
        cross_shard_claims_root: read_fixed_bytes::<32>(),
        validator_set_id: sp1_zkvm::io::read(),
        members_root: read_fixed_bytes::<32>(),
        shard_ring_version: sp1_zkvm::io::read(),
        kyc_status_root: read_fixed_bytes::<32>(),
        burn_egress_root: read_fixed_bytes::<32>(),
        depin_legacy_lock_root: read_fixed_bytes::<32>(),
        pending_lock_root: read_fixed_bytes::<32>(),
        roster_commit_root: read_fixed_bytes::<32>(),
        replica_ring_root: read_fixed_bytes::<32>(),
        replica_ring_epoch: sp1_zkvm::io::read(),
        replica_ring_leaf_count: sp1_zkvm::io::read(),
        constitution_hash: read_fixed_bytes::<32>(),
        aggregate_signature: read_fixed_bytes::<96>(),
    }
}

/// Deserialize a 145-byte [`AggregatedConsensusProof`] from SP1 stdin.
///
/// The trailing 16-byte `_reserved` field is read, asserted all-zero, and
/// **discarded** — it is not stored in the returned struct to prevent covert
/// channels (audit fix L-04).
pub fn read_consensus_proof() -> AggregatedConsensusProof {
    let signature = read_fixed_bytes::<96>();
    let signers_bitfield = read_fixed_bytes::<33>();
    let reserved = read_fixed_bytes::<16>();
    assert_eq!(
        reserved, [0u8; 16],
        "Reserved field in consensus proof must be all-zero"
    );
    AggregatedConsensusProof {
        signature,
        signers_bitfield,
    }
}

/// Deserialize the 32-byte `prev_commit_digest` from SP1 stdin (Option C / migration WS-F).
///
/// Wire position: immediately **after** the 145-byte consensus proof, only on the
/// sunset-consensus **v3** witness path (`witness_version = 0x14`). The digest is
/// the quorum's commitment to block N−1 carried in block N's `PrevCommit` header
/// extension; the guest feeds it to [`crate::hash::hash_block_header_v3`]. A forged
/// digest fails BLS aggregate verification (the committee signed the real one), so
/// no in-guest preimage inspection is required.
pub fn read_prev_commit_digest() -> [u8; 32] {
    read_fixed_bytes::<32>()
}

/// Deserialize a G2 [`ZkBridgeAttestation`] from SP1 stdin (fields 9–12 in withdrawal-v3).
///
/// Wire order:
/// 1. `signature: [u8; 96]`        — BLS aggregate signature (`BRIDGE_WITNESS_DST`)
/// 2. `signers_bitfield: [u8; 33]` — epoch-K Signing committee signer mask
/// 3. `epoch_index: u64`           — signing committee epoch K
/// 4. `_reserved: [u8; 16]`        — must be all-zero
pub fn read_bridge_attestation() -> ZkBridgeAttestation {
    let signature = read_fixed_bytes::<96>();
    let signers_bitfield = read_fixed_bytes::<33>();
    let epoch_index: u64 = sp1_zkvm::io::read();
    let reserved = read_fixed_bytes::<16>();
    assert_eq!(
        reserved, [0u8; 16],
        "Reserved field in bridge attestation must be all-zero"
    );
    ZkBridgeAttestation {
        signature,
        signers_bitfield,
        epoch_index,
    }
}

/// Deserialize a [`StateProof`] from SP1 stdin.
///
/// # Parameters
/// * `min_nodes`      — minimum Merkle depth (use `1` for withdrawal circuits,
///                      `0` for the governance circuit's single-leaf-tree model).
/// * `leaf_data_len`  — exact expected byte length of the leaf data.
///
/// # Panics
/// Panics on malformed node count, leaf-data length mismatch, or depth violations.
pub fn read_state_proof(min_nodes: u32, leaf_data_len: u32) -> StateProof {
    const MAX_MERKLE_NODES: u32 = 32;

    let node_count: u32 = sp1_zkvm::io::read();
    assert!(
        node_count >= min_nodes,
        "Merkle path has too few nodes: {} < {} (minimum depth requirement)",
        node_count,
        min_nodes
    );
    assert!(
        node_count <= MAX_MERKLE_NODES,
        "Merkle path has too many nodes: {} > {}",
        node_count,
        MAX_MERKLE_NODES
    );
    let mut proof_path = Vec::with_capacity(node_count as usize);
    for _ in 0..node_count {
        proof_path.push(MerkleNode {
            sibling: read_fixed_bytes::<32>(),
            is_left: sp1_zkvm::io::read(),
        });
    }
    let actual_len: u32 = sp1_zkvm::io::read();
    assert_eq!(
        actual_len, leaf_data_len,
        "leaf_data length must be exactly {} bytes, got {}",
        leaf_data_len, actual_len
    );
    let leaf_data = read_vec_exact(leaf_data_len);
    StateProof {
        proof_path,
        leaf_data,
    }
}

// ─────────────────────────────────────────────────────────────────────────────
// §11.2 circuit_type_id + per-ELF witness_version (stdin bytes 0–1)
// ─────────────────────────────────────────────────────────────────────────────

/// Read stdin byte0 `circuit_type_id` + byte1 `witness_version`; dual-assert both (§11.3).
///
/// Returns the validated `witness_version` for downstream branching (e.g. withdrawal v2/v3).
pub fn read_stdin_circuit_header(expected_circuit_type_id: u8, expected_witness_version: u8) -> u8 {
    let circuit_type_id: u8 = sp1_zkvm::io::read();
    assert_eq!(
        circuit_type_id, expected_circuit_type_id,
        "circuit_type_id mismatch: expected 0x{:02x}, got 0x{:02x}",
        expected_circuit_type_id, circuit_type_id
    );
    let witness_version: u8 = sp1_zkvm::io::read();
    assert_eq!(
        witness_version, expected_witness_version,
        "witness_version mismatch: expected 0x{:02x}, got 0x{:02x}",
        expected_witness_version, witness_version
    );
    witness_version
}

/// Like [`read_stdin_circuit_header`] but allows multiple per-ELF witness versions (withdrawal legacy).
pub fn read_stdin_circuit_header_any_version(
    expected_circuit_type_id: u8,
    allowed_witness_versions: &[u8],
) -> u8 {
    let circuit_type_id: u8 = sp1_zkvm::io::read();
    assert_eq!(
        circuit_type_id, expected_circuit_type_id,
        "circuit_type_id mismatch: expected 0x{:02x}, got 0x{:02x}",
        expected_circuit_type_id, circuit_type_id
    );
    let witness_version: u8 = sp1_zkvm::io::read();
    assert!(
        allowed_witness_versions.contains(&witness_version),
        "witness_version mismatch: expected one of {:?}, got 0x{:02x}",
        allowed_witness_versions,
        witness_version
    );
    witness_version
}
