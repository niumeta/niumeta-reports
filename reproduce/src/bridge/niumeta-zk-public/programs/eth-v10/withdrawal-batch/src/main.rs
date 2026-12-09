//! # NiuMeta → Ethereum withdrawal batch guest (`circuit_type_id = 0xE1`, witness `0x02`, PV v3)
//!
//! Proves, for `NiuMetaBatchAtm.submitBatch` (P3-A §10.3, 23 words):
//!
//! 1. Hand-off chain from the anchored committee (`prev_anchor`, anchor commit v2 incl. `pk_root`)
//!    to the end committee (see `niumeta_zk_eth_batch::guest`); same-root hops allowed (G-5).
//! 2. The end committee 99/129 bridge-witness-signed a NiuMeta block of this shard (binds
//!    `burn_egress_root`).
//! 3. The status leaf (§10.7) opens to that root ⇒ `sealed_total` (R2-a), `halt` (R2-b), and the
//!    signed status time used by every time rule below (block `timestamp` is NOT signed).
//! 4. Every leaf (78 B v2) opens to that root; strictly ascending ids; per-leaf G-7 bounds
//!    `min ≤ amount ≤ hourlyCapOf(d−1)`, `max_fee < amount`, G-1 `t < claim_not_after ≤ t + window`.
//! 5. Output: keccak leaf root over `leafHashOf` v2, Σ amount, `policy_digest` (§10.8).
//!
//! `atm`, `batch_seq`, `fee_recipient` and the policy values are prover inputs; the contract binds
//! `atm`, `policy_digest` and checks `batch_seq` uniqueness (vault nullifier closes double pay).
//!
//! ## Stdin (P3-A §10.10)
//!
//! `0xE1, 0x02`, `genesis_hash[32]`, `shard: u16`, policy 6 × u64, hand-off chain, attested batch
//! block, status proof `read_state_proof(0, 36)`, `batch_seq: u64`, `atm[20]`, `fee_recipient[20]`,
//! `leaf_count: u32`, per leaf `read_state_proof(1, 78)`.
#![no_std]
#![no_main]

extern crate alloc;

sp1_zkvm::entrypoint!(main);

use alloc::vec::Vec;
use niumeta_zk_crypto_sp1v10::{io::{read_fixed_bytes, read_state_proof}, merkle::verify_merkle_proof};
use niumeta_zk_eth_batch::{
    abi::{anchor_commit, encode_batch_pv, keccak_merkle_root, leaf_hash, BatchPv, ContractLeaf},
    guest::{
        read_and_verify_attested_header, read_and_verify_handoff_chain, read_circuit_header,
        read_genesis_and_network_id, read_policy, read_shard, read_status,
    },
    leaf::{eth_egress_leaf_key, EthEgressLeaf, ETH_EGRESS_LEAF_LEN},
    MAX_LEAVES,
};

const CIRCUIT_TYPE_ID: u8 = 0xE1;
const WITNESS_VERSION: u8 = 0x02;

include!(concat!(env!("OUT_DIR"), "/network_id.rs"));

pub fn main() {
    assert_ne!(CHAIN_ID, 0, "CHAIN_ID zero");
    read_circuit_header(CIRCUIT_TYPE_ID, WITNESS_VERSION);
    let net = read_genesis_and_network_id();
    let shard = read_shard();
    let policy = read_policy();

    let chain = read_and_verify_handoff_chain(shard, &net, 0);
    let header = read_and_verify_attested_header(shard, &chain.end, &chain.end_keys, &net);
    let status = read_status(&header, shard);

    let batch_seq: u64 = sp1_zkvm::io::read();
    let atm: [u8; 20] = read_fixed_bytes::<20>();
    assert_ne!(atm, [0u8; 20], "atm must be non-zero");
    let fee_recipient: [u8; 20] = read_fixed_bytes::<20>();
    let leaf_count: u32 = sp1_zkvm::io::read();
    assert!(leaf_count >= 1, "empty batch");
    assert!(leaf_count <= MAX_LEAVES, "leaf_count > 4096");

    let mut hashes: Vec<[u8; 32]> = Vec::with_capacity(leaf_count as usize);
    let mut total: u128 = 0;
    let mut last_id: Option<[u8; 32]> = None;
    for i in 0..leaf_count {
        let sp = read_state_proof(1, ETH_EGRESS_LEAF_LEN as u32);
        let leaf = EthEgressLeaf::parse_strict(&sp.leaf_data);
        leaf.check_policy(&policy, status.time);
        if let Some(prev) = last_id {
            assert!(prev < leaf.egress_outbox_id, "leaves must be strictly ascending by egress_outbox_id");
        }
        last_id = Some(leaf.egress_outbox_id);
        verify_merkle_proof(
            &header.burn_egress_root,
            &eth_egress_leaf_key(&leaf.egress_outbox_id),
            &sp.leaf_data,
            &sp.proof_path,
        );
        total += leaf.amount_usdc6 as u128;
        hashes.push(leaf_hash(
            shard,
            batch_seq,
            &ContractLeaf {
                index: i,
                withdrawal_id: leaf.egress_outbox_id,
                recipient: leaf.recipient,
                amount: leaf.amount_usdc6 as u128,
                max_fee: leaf.max_fee_usdc6 as u128,
                claim_not_after: leaf.claim_not_after,
            },
        ));
    }

    let pv = encode_batch_pv(&BatchPv {
        chain_id: CHAIN_ID,
        network_id_word: net,
        atm,
        shard,
        batch_seq,
        prev_anchor: anchor_commit(&net, shard, &chain.start),
        prev_start_height: chain.start.start_height,
        end: chain.end,
        leaf_root: keccak_merkle_root(&hashes),
        leaf_count,
        total_amount: total,
        fee_recipient,
        status,
        policy_digest: policy.digest(),
    });
    sp1_zkvm::io::commit_slice(&pv);
}
