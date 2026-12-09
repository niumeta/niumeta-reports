//! # NiuMeta → Ethereum anchor keep-alive / shard-activation guest (`circuit_type_id = 0xE2`,
//! witness `0x02`, PV v3)
//!
//! One ELF, two modes (one vkey / image id, P1 C-5 decision ③), selected by a stdin byte:
//!
//! - **mode 0x02 keep-alive** (P3-A §10.4): per listed shard (strictly ascending, 1..=40) a hand-off
//!   chain (0..=256 hops; same-root hops allowed, G-5) plus a block attested by the chain-END
//!   committee whose `burn_egress_root` opens the status leaf ⇒ `sealed_total` / `halt`.
//!   0-hop entries are status-only reports; whether the contract accepts them is the contract's rule.
//! - **mode 0x03 activation** (§10.5): sponsor chain, then the end committee's block whose
//!   `state_root` single-leaf commits the activation leaf, and the new shard's PoP-checked committee.
//!
//! Stdin: `0xE2, 0x02`, `genesis_hash[32]`, `mode: u8`, `atm[20]`; mode 0x02: `count: u32`, per entry
//! `shard: u16`, chain, attested status block, status proof; mode 0x03: `sponsor_shard: u16`,
//! chain, attested activation block, activation proof (empty path, 61 B), 129 × (pk, principal, pop).
#![no_std]
#![no_main]

extern crate alloc;

sp1_zkvm::entrypoint!(main);

use alloc::vec::Vec;
use niumeta_zk_eth_batch::{
    abi::{anchor_commit, encode_activate_pv, encode_keepalive_pv, ActivatePv, KeepAliveEntry, MODE_ACTIVATE, MODE_KEEPALIVE},
    guest::{
        read_and_verify_activation, read_and_verify_attested_header, read_and_verify_handoff_chain,
        read_circuit_header, read_genesis_and_network_id, read_shard, read_status,
    },
    MAX_KEEPALIVE_SHARDS,
};

const CIRCUIT_TYPE_ID: u8 = 0xE2;
const WITNESS_VERSION: u8 = 0x02;

include!(concat!(env!("OUT_DIR"), "/network_id.rs"));

fn read_atm() -> [u8; 20] {
    let v = sp1_zkvm::io::read_vec();
    assert_eq!(v.len(), 20, "atm: expected 20 bytes");
    let mut a = [0u8; 20];
    a.copy_from_slice(&v);
    assert_ne!(a, [0u8; 20], "atm must be non-zero");
    a
}

pub fn main() {
    assert_ne!(CHAIN_ID, 0, "CHAIN_ID zero");
    read_circuit_header(CIRCUIT_TYPE_ID, WITNESS_VERSION);
    let net = read_genesis_and_network_id();
    let mode: u8 = sp1_zkvm::io::read();
    let atm = read_atm();
    if mode == MODE_KEEPALIVE {
        let count: u32 = sp1_zkvm::io::read();
        assert!(count >= 1 && count <= MAX_KEEPALIVE_SHARDS, "keepalive: count out of range");
        let mut entries: Vec<KeepAliveEntry> = Vec::with_capacity(count as usize);
        for _ in 0..count {
            let shard = read_shard();
            if let Some(last) = entries.last() {
                assert!(shard > last.shard, "keepalive: shards must be strictly ascending");
            }
            let chain = read_and_verify_handoff_chain(shard, &net, 0);
            let header = read_and_verify_attested_header(shard, &chain.end, &chain.end_keys, &net);
            let status = read_status(&header, shard);
            entries.push(KeepAliveEntry {
                shard,
                prev_anchor: anchor_commit(&net, shard, &chain.start),
                prev_start_height: chain.start.start_height,
                end: chain.end,
                status,
                committee_unchanged: chain.committee_unchanged,
            });
        }
        sp1_zkvm::io::commit_slice(&encode_keepalive_pv(CHAIN_ID, &net, &atm, &entries));
    } else if mode == MODE_ACTIVATE {
        let sponsor = read_shard();
        let chain = read_and_verify_handoff_chain(sponsor, &net, 0);
        let (shard, end) = read_and_verify_activation(sponsor, &chain, &net);
        sp1_zkvm::io::commit_slice(&encode_activate_pv(&ActivatePv {
            chain_id: CHAIN_ID,
            network_id_word: net,
            atm,
            sponsor_shard: sponsor,
            sponsor_prev_anchor: anchor_commit(&net, sponsor, &chain.start),
            sponsor_prev_start_height: chain.start.start_height,
            shard,
            end,
        }));
    } else {
        panic!("keepalive: unknown mode");
    }
}
