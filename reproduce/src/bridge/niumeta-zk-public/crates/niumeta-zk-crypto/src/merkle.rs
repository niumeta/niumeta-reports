//! Merkle inclusion-proof verification (Blake3, domain-separated).
//!
//! ## Hashing scheme
//!
//! Leaf hash:
//! ```text
//! blake3(0x00 || leaf_key || leaf_data)
//! ```
//!
//! Internal node hash:
//! ```text
//! blake3(0x01 || left_child || right_child)
//! ```
//!
//! The `is_left` flag in [`niumeta_zk_types::MerkleNode`] indicates whether
//! the **current** hash is the left child (sibling goes right) or vice-versa.

use niumeta_zk_types::MerkleNode;

use crate::hash::{HASH_DOMAIN_MERKLE_LEAF, HASH_DOMAIN_MERKLE_NODE};

/// Verify a Merkle inclusion proof.
///
/// Recomputes the root by hashing the leaf up through `proof_path` and asserts
/// the result equals `expected_root`.
///
/// # Panics
/// Panics if the computed root does not match `expected_root`.
pub fn verify_merkle_proof(
    expected_root: &[u8; 32],
    leaf_key: &[u8; 32],
    leaf_data: &[u8],
    proof_path: &[MerkleNode],
) {
    let mut current = {
        let mut hasher = blake3::Hasher::new();
        hasher.update(&[HASH_DOMAIN_MERKLE_LEAF]);
        hasher.update(leaf_key);
        hasher.update(leaf_data);
        *hasher.finalize().as_bytes()
    };
    for node in proof_path {
        let mut hasher = blake3::Hasher::new();
        hasher.update(&[HASH_DOMAIN_MERKLE_NODE]);
        if node.is_left {
            hasher.update(&current);
            hasher.update(&node.sibling);
        } else {
            hasher.update(&node.sibling);
            hasher.update(&current);
        }
        current = *hasher.finalize().as_bytes();
    }
    assert_eq!(
        &current, expected_root,
        "Merkle proof verification failed: computed root does not match state_root"
    );
}
