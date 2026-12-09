//! zkVM-side: SP1 stdin readers and committee verification (feature `guest`).
//!
//! Reuses, unchanged, the 6.2.3 guests' primitives (compiled from the same source files via
//! `niumeta-zk-crypto-sp1v10`): `read_block_header`, `read_bridge_attestation`,
//! `read_state_proof`, `assert_committee_keys_canonical` / `CanonicalCommitteeKeys`,
//! `verify_signers_subset`, `popcount`, `verify_committee_pop_proofs_sp1`,
//! `hash_bridge_attestation_message`, `verify_bridge_witness_signature_sp1`,
//! `compute_committee_root`, `verify_merkle_proof`.
//!
//! ## Stdin wire format of a hand-off chain (`read_and_verify_handoff_chain`)
//!
//! | # | Field | Host call |
//! |---|---|---|
//! | 1 | start `epoch: u64` | `write(&u64)` |
//! | 2 | start `committee_root: [u8;32]` | `write_slice` |
//! | 3 | start `start_height: u64`, `start_time: u64` | `write` ×2 |
//! | 4 | 129 × start committee pubkey `[u8;48]` (canonical ascending) | `write_slice` ×129 |
//! | 5 | `hop_count: u32` | `write` |
//! | 6 | per hop: attested block (below), then `read_state_proof(0, 99)` (path MUST be empty, leaf = hand-off leaf), then 129 × (`pk[48]`, `principal[32]`, `pop[96]`) of the incoming committee | |
//!
//! Attested block (`read_and_verify_attested_header`): `read_block_header()` fields,
//! `read_bridge_attestation()` (sig, bitfield, epoch_index, 16 B zero), `signer_count: u32`,
//! `signer_count × pk[48]`.

use alloc::vec::Vec;
use niumeta_zk_crypto_sp1v10::{
    bls::{assert_committee_keys_canonical, popcount, verify_signers_subset, CanonicalCommitteeKeys},
    bls_sp1_precompile::{verify_bridge_witness_signature_sp1, verify_committee_pop_proofs_sp1},
    hash::{compute_committee_root, hash_bridge_attestation_message},
    io::{read_block_header, read_bridge_attestation, read_fixed_bytes, read_state_proof},
    merkle::verify_merkle_proof,
};
use niumeta_zk_types::BlockHeader;

use crate::abi::{eip2537_g1_from_uncompressed, pk_root, Endpoint, LeafPolicy, StatusOut};
use crate::handoff::{
    check_span, check_transition, ActivationLeaf, HandoffLeaf, ACTIVATION_LEAF_LEN, HANDOFF_LEAF_LEN,
};
use crate::leaf::{StatusLeaf, STATUS_LEAF_LEN};
use crate::{COMMITTEE_SIZE, MAX_HANDOFF_HOPS, MAX_SHARD_ID, SIGNER_THRESHOLD};

/// `pk_root` of a canonical 129-key committee (P3-A §10.2): each compressed key is decompressed
/// (on-curve check; subgroup membership is established by PoP / deploy trust, as for signing),
/// identity rejected, re-encoded EIP-2537 (128 B), keccak Merkle root.
pub fn committee_pk_root(keys: &[[u8; 48]]) -> [u8; 32] {
    assert_eq!(keys.len(), COMMITTEE_SIZE as usize, "pk_root: committee size");
    let mut eip: Vec<[u8; 128]> = Vec::with_capacity(keys.len());
    for (i, k) in keys.iter().enumerate() {
        let p: sp1_bls12_381::G1Affine = Option::from(sp1_bls12_381::G1Affine::from_compressed_unchecked(k))
            .unwrap_or_else(|| panic!("pk_root: G1 key decompression failed at index {}", i));
        assert!(!bool::from(p.is_identity()), "pk_root: identity key at index {}", i);
        eip.push(eip2537_g1_from_uncompressed(&p.to_uncompressed()));
    }
    pk_root(&eip)
}

/// Read the C-8 leaf policy (6 × u64, P3-A §10.8) and check its shape.
pub fn read_policy() -> LeafPolicy {
    let p = LeafPolicy {
        deployed_at: sp1_zkvm::io::read(),
        min_withdrawal: sp1_zkvm::io::read(),
        hourly_cap_initial: sp1_zkvm::io::read(),
        hourly_cap_step: sp1_zkvm::io::read(),
        hourly_cap_final: sp1_zkvm::io::read(),
        claim_window: sp1_zkvm::io::read(),
    };
    p.check();
    p
}

/// Read the status-leaf proof (`read_state_proof(0, 36)`) and open it against the attested
/// `burn_egress_root` (P3-A §10.7): shard == `shard`, height ≤ attested block height.
pub fn read_status(header: &BlockHeader, shard: u16) -> StatusOut {
    let sp = read_state_proof(0, STATUS_LEAF_LEN as u32);
    let st = StatusLeaf::parse_strict(&sp.leaf_data);
    assert_eq!(st.shard, shard, "status leaf: shard mismatch");
    assert!(st.height <= header.height, "status leaf: height after attested block");
    verify_merkle_proof(&header.burn_egress_root, &st.key(), &sp.leaf_data, &sp.proof_path);
    StatusOut { sealed_total: st.sealed_total, flags: st.flags, height: st.height, time: st.time }
}

/// Read `circuit_type_id` + `witness_version` (stdin bytes 0–1, §11.2 convention).
pub fn read_circuit_header(type_id: u8, version: u8) {
    niumeta_zk_crypto_sp1v10::io::read_stdin_circuit_header(type_id, version);
}

/// Reads the 32-byte NiuMeta genesis hash (right after the circuit header) and returns it with
/// the derived `network_id` word (E-4).
pub fn read_genesis_and_network_id() -> [u8; 32] {
    let gh = read_fixed_bytes::<32>();
    assert_ne!(gh, [0u8; 32], "genesis_hash must be non-zero");
    crate::abi::network_id_from_genesis(&gh)
}

pub fn read_shard() -> u16 {
    let shard: u16 = sp1_zkvm::io::read();
    assert!(shard <= MAX_SHARD_ID, "shard out of range (max 39)");
    shard
}

fn assert_signers_bitfield_in_range(bf: &[u8; 33]) {
    assert_eq!(bf[16] & 0xFE, 0, "signers_bitfield byte 16: out-of-range bits must be zero");
    assert!(bf[17..].iter().all(|&b| b == 0), "signers_bitfield bytes 17-32 must be zero");
}

/// Read one NiuMeta block header + 99/129 bridge-witness attestation by committee `cur`
/// (`keys`), verify it, and return the header (whose `state_root` / `burn_egress_root` are now
/// committee-attested).
pub fn read_and_verify_attested_header(
    shard: u16,
    cur: &Endpoint,
    keys: &[[u8; 48]],
    network_id: &[u8],
) -> BlockHeader {
    let header = read_block_header();
    assert_ne!(header.height, 0, "block height cannot be zero");
    assert_eq!(header.shard_id as u16, shard, "attested header: shard mismatch");
    assert!(
        header.height >= cur.start_height,
        "attested header: height before signing committee's start height"
    );
    let att = read_bridge_attestation();
    assert_signers_bitfield_in_range(&att.signers_bitfield);
    assert_eq!(att.epoch_index, cur.epoch, "attestation epoch != signing committee epoch");

    let signer_count: u32 = sp1_zkvm::io::read();
    assert!(signer_count <= COMMITTEE_SIZE, "signer_count > 129");
    let mut signer_keys: Vec<[u8; 48]> = Vec::with_capacity(signer_count as usize);
    for _ in 0..signer_count {
        signer_keys.push(read_fixed_bytes::<48>());
    }
    verify_signers_subset(&att.signers_bitfield, keys, &signer_keys);
    let n = popcount(&att.signers_bitfield);
    assert!(n >= SIGNER_THRESHOLD, "threshold not met: {} < 99", n);
    assert_eq!(n, signer_count, "popcount != signer_count");

    let msg = hash_bridge_attestation_message(&header, att.epoch_index, network_id);
    verify_bridge_witness_signature_sp1(&signer_keys, &msg, &att.signature);
    header
}

/// Read the 129-key committee of an already-anchored endpoint (no PoP: its root was either
/// produced by a previous hop of this circuit, which verified PoP, or is the deploy-time
/// genesis anchor — same trust as the 6.2.3 `withdrawal` guest's R₀ rule).
fn read_anchored_committee(root: &[u8; 32]) -> Vec<[u8; 48]> {
    let mut keys = Vec::with_capacity(COMMITTEE_SIZE as usize);
    for _ in 0..COMMITTEE_SIZE {
        keys.push(read_fixed_bytes::<48>());
    }
    assert_committee_keys_canonical(&keys);
    assert_eq!(&compute_committee_root(&keys), root, "start committee keys do not match root");
    keys
}

/// Read the incoming committee of a hop: canonical, PoP for every member, root == `to_root`
/// (constraint 1d of the 6.2.3 rotation guest).
fn read_incoming_committee(to_root: &[u8; 32]) -> Vec<[u8; 48]> {
    let mut raw = Vec::with_capacity(COMMITTEE_SIZE as usize);
    let mut principals = Vec::with_capacity(COMMITTEE_SIZE as usize);
    let mut pops = Vec::with_capacity(COMMITTEE_SIZE as usize);
    for _ in 0..COMMITTEE_SIZE {
        raw.push(read_fixed_bytes::<48>());
        principals.push(read_fixed_bytes::<32>());
        pops.push(read_fixed_bytes::<96>());
    }
    let canon = CanonicalCommitteeKeys::new(raw);
    verify_committee_pop_proofs_sp1(canon.as_slice(), &principals, &pops);
    assert_eq!(
        &compute_committee_root(canon.as_slice()),
        to_root,
        "incoming committee keys do not match hand-off to_root"
    );
    canon.as_slice().to_vec()
}

/// Verified chain; `start.pk_root` / `end.pk_root` are filled (§10.2).
pub struct VerifiedChain {
    pub start: Endpoint,
    pub end: Endpoint,
    pub end_keys: Vec<[u8; 48]>,
    pub hops: u32,
    /// Every hop was a same-root hand-off (true for 0 hops).
    pub committee_unchanged: bool,
}

/// Read and verify a hand-off chain for `shard` (format in module docs).
/// `min_hops`: 0 for withdrawal batches, 1 for keep-alive.
pub fn read_and_verify_handoff_chain(shard: u16, network_id: &[u8], min_hops: u32) -> VerifiedChain {
    let mut start = Endpoint {
        epoch: sp1_zkvm::io::read(),
        committee_root: read_fixed_bytes::<32>(),
        pk_root: [0u8; 32],
        start_height: sp1_zkvm::io::read(),
        start_time: sp1_zkvm::io::read(),
    };
    assert_ne!(start.committee_root, [0u8; 32], "start committee root is zero");
    let mut keys = read_anchored_committee(&start.committee_root);
    start.pk_root = committee_pk_root(&keys);
    let hops: u32 = sp1_zkvm::io::read();
    assert!(hops >= min_hops, "hand-off chain too short");
    assert!(hops <= MAX_HANDOFF_HOPS, "hand-off chain too long");

    let mut cur = start;
    cur.pk_root = [0u8; 32];
    let mut unchanged = true;
    for _ in 0..hops {
        let header = read_and_verify_attested_header(shard, &cur, &keys, network_id);
        let sp = read_state_proof(0, HANDOFF_LEAF_LEN as u32);
        // Same interim rule as the 6.2.3 rotation guest (BE-001): single-leaf commitment in
        // `state_root` only; multi-node Merkle against the flat account root is forbidden.
        assert!(sp.proof_path.is_empty(), "hand-off: multi-node path against state_root forbidden");
        let leaf = HandoffLeaf::parse_strict(&sp.leaf_data);
        verify_merkle_proof(&header.state_root, &leaf.key(), &sp.leaf_data, &sp.proof_path);
        let next = check_transition(shard, &cur, &leaf);
        unchanged &= next.committee_root == cur.committee_root;
        keys = read_incoming_committee(&next.committee_root);
        cur = next;
    }
    check_span(&start, &cur);
    cur.pk_root = if hops == 0 { start.pk_root } else { committee_pk_root(&keys) };
    VerifiedChain { start, end: cur, end_keys: keys, hops, committee_unchanged: unchanged }
}

/// C-5 activation (P3-A §10.5): after the sponsor chain, read the block attested by the chain-end
/// committee, the activation leaf (same carrier rule as a hand-off leaf: single leaf in
/// `state_root`, empty path), and the new shard's 129 × (pk, principal, PoP) committee; returns
/// `(new_shard, endpoint with pk_root)`.
pub fn read_and_verify_activation(sponsor: u16, chain: &VerifiedChain, network_id: &[u8]) -> (u16, Endpoint) {
    let header = read_and_verify_attested_header(sponsor, &chain.end, &chain.end_keys, network_id);
    let sp = read_state_proof(0, ACTIVATION_LEAF_LEN as u32);
    assert!(sp.proof_path.is_empty(), "activation: multi-node path against state_root forbidden");
    let leaf = ActivationLeaf::parse_strict(&sp.leaf_data, sponsor);
    verify_merkle_proof(&header.state_root, &leaf.key(), &sp.leaf_data, &sp.proof_path);
    let keys = read_incoming_committee(&leaf.to.committee_root);
    let mut e = leaf.to;
    e.pk_root = committee_pk_root(&keys);
    (leaf.new_shard, e)
}
