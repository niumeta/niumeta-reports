//! P3-A host (PV v3, §10): deterministic fixtures → SP1 6.10.0 executor (cycles, public values,
//! golden vectors, negative cases), canonical §10.11 witness export for the independent RISC Zero
//! guests (differential testing), byte-mutation differential corpus, and optional CPU proving.
//!
//! Usage:
//!   niumeta-eth-batch-host matrix   <withdrawal-batch.elf> <keepalive.elf> <out_dir> [<wit_dir>]
//!   niumeta-eth-batch-host negative <withdrawal-batch.elf> <keepalive.elf> [<wit_dir>]
//!   niumeta-eth-batch-host mutate   <withdrawal-batch.elf> <keepalive.elf> <wit_dir> <per_case>
//!   niumeta-eth-batch-host vkey     <elf>...
//!   niumeta-eth-batch-host prove    <withdrawal-batch.elf> <leaves> <hops> <out_dir> [plonk]
//!   niumeta-eth-batch-host prove-canon <elf> <witness.bin> <sp1.frames> <out_dir> [execute|compressed|plonk]
//!
//! `prove-canon` is the production entry of `tools/bridge-eth-prover` (outbound `prove_ext`): it replays a §10.11
//! canonical stream into SP1 stdin frames with the caller's frame plan (one token per line: `u8` `u16` `u32` `u64`
//! `bool` `s<len>`, exactly `sp1_from` below), executes (writes `pv.hex`), and for `compressed` / `plonk` proves,
//! verifies and writes `plonk.hex` (`SP1ProofWithPublicValues::bytes()`, what `ISP1Verifier.verifyProof` takes),
//! `vkey.txt`. Default `execute`.
//!
//! `<wit_dir>` receives `<case>.wit` (§10.11 canonical byte stream) + `<case>.expect`
//! (`pv <hex>` or `reject`) + `<case>.kind` (`batch` / `keepalive`).
//!
//! Guests read `genesis_hash` from stdin (network_id = keccak256("NiuMeta" ‖ genesis_hash), E-4);
//! they must be built with the default `NIUMETA_ZK_CHAIN_ID=1` (the constants below). All keys are derived from fixed seeds:
//! the fixtures are byte-for-byte reproducible.

use blst::min_pk::{AggregateSignature, SecretKey, Signature};
use niumeta_zk_crypto_sp1v10::hash::{compute_committee_root, hash_bridge_attestation_message};
use niumeta_zk_eth_batch::abi::{
    anchor_commit, eip2537_g1_from_uncompressed, encode_activate_pv, encode_batch_pv, encode_keepalive_pv,
    keccak_merkle_path, keccak_merkle_root, keccak_root_from_path, leaf_hash, network_id_from_genesis, pk_path,
    pk_root, ActivatePv, BatchPv, ContractLeaf, Endpoint, KeepAliveEntry, LeafPolicy, StatusOut,
};
use niumeta_zk_eth_batch::handoff::{ActivationLeaf, HandoffLeaf};
use niumeta_zk_eth_batch::leaf::{eth_egress_leaf_key, EthEgressLeaf, StatusLeaf};
use niumeta_zk_types::BlockHeader;
use serde_json::json;
use sp1_sdk::blocking::{prelude::*, CpuProver, ProverClient};
use std::time::Instant;

/// Fixture NiuMeta genesis hash (E-4); `network_id = keccak256("NiuMeta" ‖ GENESIS_HASH)`.
const GENESIS_HASH: [u8; 32] = [0x42; 32];
fn net_id() -> [u8; 32] {
    network_id_from_genesis(&GENESIS_HASH)
}
const CHAIN_ID: u64 = 1;
const BLS_DST: &[u8] = b"NIUMETA_CHAIN_20260415_BLS_SIG_PROTOCOL_V1";
const BRIDGE_DST: &[u8] = b"NIUMETA_BRIDGE_WITNESS_V3_20260415_BLS_SIG";
const POP_PREFIX: &[u8] = b"NIUMETA_POP_V1";
const ATM: [u8; 20] = [
    0x5F, 0xbD, 0xB2, 0x31, 0x56, 0x78, 0xaf, 0xec, 0xb3, 0x67, 0xf0, 0x32, 0xd9, 0x3F, 0x64, 0x2f,
    0x64, 0x18, 0x0a, 0xa3,
];
const FEE_RECIPIENT: [u8; 20] = [0xFE; 20];
const BATCH_SEQ: u64 = 7;
const SHARD: u16 = 3;

// ─── committees ─────────────────────────────────────────────────────────────

/// C-8 mainnet policy (user-approved P-4/P-5/P-7, U-5 30 d); deployment 1 789 000 000 (fixture).
const POLICY: LeafPolicy = LeafPolicy {
    deployed_at: 1_789_000_000,
    min_withdrawal: 10_000_000,
    hourly_cap_initial: 20_000_000_000,
    hourly_cap_step: 1_000_000_000,
    hourly_cap_final: 200_000_000_000,
    claim_window: 2_592_000,
};

struct Committee {
    sks: Vec<SecretKey>,
    pks: Vec<[u8; 48]>,
    eip: Vec<[u8; 128]>,
    principals: Vec<[u8; 32]>,
    pops: Vec<[u8; 96]>,
    root: [u8; 32],
    pk_root: [u8; 32],
}

fn committee(seed: u64) -> Committee {
    let mut v: Vec<(SecretKey, [u8; 48], [u8; 32])> = (0..129u64)
        .map(|i| {
            let ikm = *blake3::hash(&[b"p3a-committee".as_slice(), &seed.to_le_bytes(), &i.to_le_bytes()].concat()).as_bytes();
            let sk = SecretKey::key_gen(&ikm, &[]).unwrap();
            let pk = sk.sk_to_pk().compress();
            let principal = *blake3::hash(&[b"p3a-principal".as_slice(), &seed.to_le_bytes(), &i.to_le_bytes()].concat()).as_bytes();
            (sk, pk, principal)
        })
        .collect();
    v.sort_by(|a, b| a.1.cmp(&b.1));
    let pops = v
        .iter()
        .map(|(sk, _, p)| sk.sign(&[POP_PREFIX, p.as_slice()].concat(), BLS_DST, &[]).compress())
        .collect();
    let pks: Vec<[u8; 48]> = v.iter().map(|x| x.1).collect();
    // Host computes the EIP-2537 keys with blst (independent of the guest's sp1_bls12_381 path).
    let eip: Vec<[u8; 128]> = v.iter().map(|x| eip2537_g1_from_uncompressed(&x.0.sk_to_pk().serialize())).collect();
    Committee {
        root: compute_committee_root(&pks),
        pk_root: pk_root(&eip),
        eip,
        principals: v.iter().map(|x| x.2).collect(),
        sks: v.into_iter().map(|x| x.0).collect(),
        pks,
        pops,
    }
}

// ─── witness writer: SP1 bincode frames + §10.11 canonical bytes ───────────

#[derive(Clone, Copy, Debug)]
enum Frame {
    U8,
    U16,
    U32,
    U64,
    Bool,
    Slice(usize),
}

/// Writes every field twice: an SP1 stdin frame and the §10.11 canonical byte stream. The frame
/// plan lets a byte-mutated canonical stream be replayed into SP1 frames (`sp1_from`).
#[derive(Clone)]
struct Wit {
    sp1: SP1Stdin,
    canon: Vec<u8>,
    frames: Vec<Frame>,
}
impl Wit {
    fn new() -> Self {
        Wit { sp1: SP1Stdin::new(), canon: vec![], frames: vec![] }
    }
    fn u8(&mut self, v: u8) { self.sp1.write(&v); self.canon.push(v); self.frames.push(Frame::U8); }
    fn u16(&mut self, v: u16) { self.sp1.write(&v); self.canon.extend_from_slice(&v.to_le_bytes()); self.frames.push(Frame::U16); }
    fn u32(&mut self, v: u32) { self.sp1.write(&v); self.canon.extend_from_slice(&v.to_le_bytes()); self.frames.push(Frame::U32); }
    fn u64(&mut self, v: u64) { self.sp1.write(&v); self.canon.extend_from_slice(&v.to_le_bytes()); self.frames.push(Frame::U64); }
    fn bool(&mut self, v: bool) { self.sp1.write(&v); self.canon.push(v as u8); self.frames.push(Frame::Bool); }
    fn bytes(&mut self, b: &[u8]) { self.sp1.write_slice(b); self.canon.extend_from_slice(b); self.frames.push(Frame::Slice(b.len())); }
}

/// Rebuild SP1 frames from a (possibly mutated) canonical stream with the original frame plan.
/// Integers are written through bincode exactly like the original; a mutated bool byte is written
/// as a raw `u8` frame (bincode encodes bool as one byte, so a value ≥ 2 reaches the guest's
/// bool decoder and is rejected there, as in the canonical parser).
fn sp1_from(frames: &[Frame], c: &[u8]) -> SP1Stdin {
    let mut s = SP1Stdin::new();
    let mut i = 0usize;
    for f in frames {
        match *f {
            Frame::U8 => { s.write(&c[i]); i += 1; }
            Frame::Bool => { s.write(&c[i]); i += 1; }
            Frame::U16 => { s.write(&u16::from_le_bytes(c[i..i + 2].try_into().unwrap())); i += 2; }
            Frame::U32 => { s.write(&u32::from_le_bytes(c[i..i + 4].try_into().unwrap())); i += 4; }
            Frame::U64 => { s.write(&u64::from_le_bytes(c[i..i + 8].try_into().unwrap())); i += 8; }
            Frame::Slice(n) => { s.write_slice(&c[i..i + n]); i += n; }
        }
    }
    assert_eq!(i, c.len());
    s
}

fn header(shard: u16, height: u64, ts: u64, state_root: [u8; 32], burn_egress_root: [u8; 32]) -> BlockHeader {
    BlockHeader {
        height,
        parent_hash: [0xAA; 32],
        state_root,
        transactions_root: [0xCC; 32],
        timestamp: ts,
        shard_id: shard as u8,
        cross_shard_receipts_root: [0; 32],
        cross_shard_claims_root: [0; 32],
        validator_set_id: 1,
        members_root: [0; 32],
        shard_ring_version: 0,
        kyc_status_root: [0; 32],
        burn_egress_root,
        depin_legacy_lock_root: [0; 32],
        pending_lock_root: [0; 32],
        roster_commit_root: [0; 32],
        replica_ring_root: [0; 32],
        replica_ring_epoch: 0,
        replica_ring_leaf_count: 0,
        constitution_hash: [0x77; 32],
        aggregate_signature: [0; 96],
    }
}

fn write_header(s: &mut Wit, h: &BlockHeader) {
    s.u64(h.height);
    s.bytes(&h.parent_hash);
    s.bytes(&h.state_root);
    s.bytes(&h.transactions_root);
    s.u64(h.timestamp);
    s.u8(h.shard_id);
    s.bytes(&h.cross_shard_receipts_root);
    s.bytes(&h.cross_shard_claims_root);
    s.u64(h.validator_set_id);
    s.bytes(&h.members_root);
    s.u32(h.shard_ring_version);
    s.bytes(&h.kyc_status_root);
    s.bytes(&h.burn_egress_root);
    s.bytes(&h.depin_legacy_lock_root);
    s.bytes(&h.pending_lock_root);
    s.bytes(&h.roster_commit_root);
    s.bytes(&h.replica_ring_root);
    s.u64(h.replica_ring_epoch);
    s.u32(h.replica_ring_leaf_count);
    s.bytes(&h.constitution_hash);
    s.bytes(&h.aggregate_signature);
}

/// Header + bridge attestation by `c` (first `n_signers` members) + signer keys.
/// `signed_header` is what the committee signs; `written` is what goes into stdin.
fn write_attested(s: &mut Wit, written: &BlockHeader, signed_header: &BlockHeader, epoch: u64, att_epoch: u64, c: &Committee, n_signers: usize) {
    let msg = hash_bridge_attestation_message(signed_header, epoch, &net_id());
    let sigs: Vec<Signature> = c.sks[..n_signers].iter().map(|sk| sk.sign(&msg, BRIDGE_DST, &[])).collect();
    let refs: Vec<&Signature> = sigs.iter().collect();
    let agg = AggregateSignature::aggregate(&refs, true).unwrap().to_signature().compress();
    let mut bf = [0u8; 33];
    for i in 0..n_signers {
        bf[i / 8] |= 1 << (i % 8);
    }
    write_header(s, written);
    s.bytes(&agg);
    s.bytes(&bf);
    s.u64(att_epoch);
    s.bytes(&[0u8; 16]);
    s.u32(n_signers as u32);
    for pk in &c.pks[..n_signers] {
        s.bytes(pk);
    }
}

fn single_leaf_root(key: &[u8; 32], data: &[u8]) -> [u8; 32] {
    *blake3::hash(&[&[0x00u8][..], key, data].concat()).as_bytes()
}

fn write_path(s: &mut Wit, path: &[([u8; 32], bool)], leaf: &[u8]) {
    s.u32(path.len() as u32);
    for (sib, is_left) in path {
        s.bytes(sib);
        s.bool(*is_left);
    }
    s.u32(leaf.len() as u32);
    s.bytes(leaf);
}

fn write_incoming(s: &mut Wit, c: &Committee, bad_pop_at: Option<usize>) {
    for k in 0..129 {
        s.bytes(&c.pks[k]);
        s.bytes(&c.principals[k]);
        let mut pop = c.pops[k];
        if bad_pop_at == Some(k) {
            pop = c.pops[(k + 1) % 129]; // a valid G2 point, wrong signer
        }
        s.bytes(&pop);
    }
}

// ─── scenarios ──────────────────────────────────────────────────────────────

#[derive(Clone, Copy, PartialEq, Debug)]
enum Neg {
    None,
    FewSigners,
    BrokenChain,
    SpanExceeded,
    BadLeafPath,
    StartRootMismatch,
    TooManyLeaves,
    NonAscendingLeaves,
    MaxFeeNotBelowAmount,
    WrongAttestationEpoch,
    ForgedBurnRoot,
    KeepaliveShardOrder,
    // v3
    AmountBelowMin,
    AmountAboveCap,
    LeafExpired,
    LeafFarFuture,
    LeafV1Format,
    StatusWrongShard,
    StatusFutureHeight,
    StatusReservedFlag,
    StatusForgedTotal,
    PolicyInitAboveFinal,
    OldWitnessVersion,
    ZeroAtm,
    BadMode,
    SameRootNoEpochAdvance,
    SameRootKeysSwapped,
    HopBadPop,
    ActSelfSponsor,
    ActWrongSponsor,
    ActBadPop,
    ActRootMismatch,
    ActNonEmptyPath,
}

#[derive(Clone, Copy, PartialEq, Debug, Default)]
struct Opt {
    same_root: bool,
    halt: bool,
}

/// Writes a hand-off chain; returns (start, end, end committee).
fn write_chain(s: &mut Wit, shard: u16, hops: u32, neg: Neg, seed: u64, o: Opt) -> (Endpoint, Endpoint, Committee) {
    let c0 = committee(seed);
    let start = Endpoint { epoch: 100 + seed, committee_root: c0.root, pk_root: c0.pk_root, start_height: 1_000_000, start_time: 1_790_000_000 };
    s.u64(start.epoch);
    s.bytes(&start.committee_root);
    s.u64(start.start_height);
    s.u64(start.start_time);
    let keys_src = if neg == Neg::StartRootMismatch { committee(seed + 999) } else { committee(seed) };
    for pk in &keys_src.pks {
        s.bytes(pk);
    }
    s.u32(hops);
    let step = if neg == Neg::SpanExceeded { 201_600 / hops.max(1) as u64 + 1 } else { 1_000 };
    let mut cur = start;
    let mut cur_c = c0;
    for i in 0..hops {
        let next_c = if o.same_root { committee(seed) } else { committee(seed * 1000 + 1 + i as u64) };
        let mut to = Endpoint {
            epoch: cur.epoch + 1,
            committee_root: next_c.root,
            pk_root: next_c.pk_root,
            start_height: cur.start_height + step,
            start_time: cur.start_time + 6_000,
        };
        if neg == Neg::SameRootNoEpochAdvance && i == 0 {
            to.epoch = cur.epoch;
        }
        let from_root = if neg == Neg::BrokenChain && i == hops - 1 && hops >= 2 { [0x07; 32] } else { cur.committee_root };
        let leaf = HandoffLeaf { shard, from_epoch: cur.epoch, from_root, to };
        let data = leaf.encode();
        let h = header(shard, to.start_height - 10, to.start_time - 60, single_leaf_root(&leaf.key(), &data), [0; 32]);
        let n = if neg == Neg::FewSigners && i == 0 { 98 } else { 99 };
        write_attested(s, &h, &h, cur.epoch, cur.epoch, &cur_c, n);
        write_path(s, &[], &data);
        if neg == Neg::SameRootKeysSwapped && i == 0 {
            write_incoming(s, &committee(seed + 777), None); // keys ≠ to_root (which == from_root)
        } else {
            write_incoming(s, &next_c, if neg == Neg::HopBadPop && i == 0 { Some(64) } else { None });
        }
        cur = Endpoint { pk_root: [0; 32], ..to };
        cur_c = next_c;
    }
    cur.pk_root = cur_c.pk_root;
    (start, cur, cur_c)
}

struct BlakeTree {
    levels: Vec<Vec<[u8; 32]>>,
}
impl BlakeTree {
    fn new(leaves: Vec<[u8; 32]>) -> Self {
        let mut l = leaves;
        l.resize(l.len().next_power_of_two().max(2), [0u8; 32]);
        let mut levels = vec![l];
        while levels.last().unwrap().len() > 1 {
            let next = levels.last().unwrap().chunks(2).map(|p| *blake3::hash(&[&[0x01u8][..], &p[0], &p[1]].concat()).as_bytes()).collect();
            levels.push(next);
        }
        BlakeTree { levels }
    }
    fn root(&self) -> [u8; 32] {
        self.levels.last().unwrap()[0]
    }
    /// (sibling, is_left = current node is the left child)
    fn path(&self, mut idx: usize) -> Vec<([u8; 32], bool)> {
        let mut p = vec![];
        for lvl in &self.levels[..self.levels.len() - 1] {
            p.push((lvl[idx ^ 1], idx & 1 == 0));
            idx >>= 1;
        }
        p
    }
}

fn batch_leaves(n: usize, status_time: u64) -> Vec<EthEgressLeaf> {
    let mut v: Vec<EthEgressLeaf> = (0..n as u64)
        .map(|i| {
            let id = *blake3::hash(&[b"p3a-egress".as_slice(), &i.to_le_bytes()].concat()).as_bytes();
            let r = *blake3::hash(&[b"p3a-recipient".as_slice(), &i.to_le_bytes()].concat()).as_bytes();
            let mut recipient = [0u8; 20];
            recipient.copy_from_slice(&r[..20]);
            EthEgressLeaf {
                egress_outbox_id: id,
                recipient,
                amount_usdc6: 10_000_000 + 1_000_000 * i + 123,
                max_fee_usdc6: 500_000,
                claim_not_after: status_time + 2_592_000 - 3_600 - i,
            }
        })
        .collect();
    v.sort_by(|a, b| a.egress_outbox_id.cmp(&b.egress_outbox_id));
    v
}

/// Status leaf + its tree: `extra` leaves (key, data) share the burn-egress tree.
struct StatusBlock {
    tree: BlakeTree,
    status: StatusLeaf,
    status_index: usize,
    status_data: Vec<u8>,
}

fn status_block(shard: u16, height: u64, time: u64, extra: &[([u8; 32], Vec<u8>)], neg: Neg, o: Opt) -> StatusBlock {
    let mut status = StatusLeaf { shard, height: height - 1, time, sealed_total: 987_654_321_000, flags: o.halt as u8 };
    let mut data = status.encode().to_vec();
    let mut tree_leaves: Vec<[u8; 32]> = extra.iter().map(|(k, d)| single_leaf_root(k, d)).collect();
    tree_leaves.push(single_leaf_root(&status.key(), &data));
    tree_leaves.push(single_leaf_root(blake3::hash(b"p3a-filler-key").as_bytes(), b"filler"));
    let status_index = extra.len();
    let tree = BlakeTree::new(tree_leaves);
    // Negative mutations are applied AFTER the tree is built (so the root is the honest one) unless
    // the mutation is "honestly committed but invalid" (wrong shard / future height / reserved bit).
    match neg {
        Neg::StatusWrongShard | Neg::StatusFutureHeight | Neg::StatusReservedFlag => {
            if neg == Neg::StatusWrongShard { status.shard = shard + 1; }
            if neg == Neg::StatusFutureHeight { status.height = height + 1; }
            data = status.encode().to_vec();
            if neg == Neg::StatusReservedFlag { data[35] |= 0x02; }
            let mut tl: Vec<[u8; 32]> = extra.iter().map(|(k, d)| single_leaf_root(k, d)).collect();
            tl.push(single_leaf_root(&status_leaf_key_for(&data), &data));
            tl.push(single_leaf_root(blake3::hash(b"p3a-filler-key").as_bytes(), b"filler"));
            return StatusBlock { tree: BlakeTree::new(tl), status, status_index, status_data: data };
        }
        Neg::StatusForgedTotal => {
            status.sealed_total += 1; // not what was committed ⇒ path fails
            data = status.encode().to_vec();
        }
        _ => {}
    }
    StatusBlock { tree, status, status_index, status_data: data }
}

fn status_leaf_key_for(data: &[u8]) -> [u8; 32] {
    niumeta_zk_eth_batch::leaf::status_leaf_key(u16::from_le_bytes([data[1], data[2]]))
}

fn status_out(s: &StatusLeaf) -> StatusOut {
    StatusOut { sealed_total: s.sealed_total, flags: s.flags, height: s.height, time: s.time }
}

fn write_policy(s: &mut Wit, p: &LeafPolicy) {
    for v in [p.deployed_at, p.min_withdrawal, p.hourly_cap_initial, p.hourly_cap_step, p.hourly_cap_final, p.claim_window] {
        s.u64(v);
    }
}

struct Case {
    wit: Wit,
    expected_pv: Vec<u8>,
    json: serde_json::Value,
    kind: &'static str,
}

fn build_batch(n_leaves: usize, hops: u32, neg: Neg, o: Opt) -> Case {
    let mut s = Wit::new();
    s.u8(0xE1);
    s.u8(if neg == Neg::OldWitnessVersion { 0x01 } else { 0x02 });
    s.bytes(&GENESIS_HASH);
    s.u16(SHARD);
    let mut policy = POLICY;
    if neg == Neg::PolicyInitAboveFinal {
        policy.hourly_cap_initial = policy.hourly_cap_final + 1;
    }
    write_policy(&mut s, &policy);
    let (start, end, end_c) = write_chain(&mut s, SHARD, hops, neg, 1, o);

    let blk_h = end.start_height + 50;
    let status_time = end.start_time + 300;
    let mut leaves = batch_leaves(n_leaves, status_time);
    match neg {
        Neg::MaxFeeNotBelowAmount => leaves[0].max_fee_usdc6 = leaves[0].amount_usdc6,
        Neg::AmountBelowMin => { leaves[0].amount_usdc6 = 9_999_999; leaves[0].max_fee_usdc6 = 1; }
        Neg::AmountAboveCap => leaves[0].amount_usdc6 = policy.leaf_cap(status_time) as u64 + 1,
        Neg::LeafExpired => leaves[0].claim_not_after = status_time,
        Neg::LeafFarFuture => leaves[0].claim_not_after = status_time + 2_592_000 + 1,
        _ => {}
    }
    let mut written_order: Vec<usize> = (0..leaves.len()).collect();
    if neg == Neg::NonAscendingLeaves && leaves.len() >= 2 {
        written_order.swap(0, 1);
    }
    let leaf_bytes = |l: &EthEgressLeaf| -> Vec<u8> {
        if neg == Neg::LeafV1Format { l.encode()[..70].to_vec() } else { l.encode().to_vec() }
    };
    let extra: Vec<([u8; 32], Vec<u8>)> = leaves.iter().map(|l| (eth_egress_leaf_key(&l.egress_outbox_id), leaf_bytes(l))).collect();
    let sb = status_block(SHARD, blk_h, status_time, &extra, neg, o);

    let signed = header(SHARD, blk_h, status_time + 9_999, [0xBB; 32], sb.tree.root());
    let mut written = signed.clone_hdr();
    if neg == Neg::ForgedBurnRoot {
        written.burn_egress_root = [0x66; 32];
    }
    let att_epoch = if neg == Neg::WrongAttestationEpoch { end.epoch + 1 } else { end.epoch };
    let n_sig = if neg == Neg::FewSigners && hops == 0 { 98 } else { 99 };
    write_attested(&mut s, &written, &signed, att_epoch, att_epoch, &end_c, n_sig);
    write_path(&mut s, &sb.tree.path(sb.status_index), &sb.status_data);

    s.u64(BATCH_SEQ);
    s.bytes(if neg == Neg::ZeroAtm { &[0u8; 20] } else { &ATM });
    s.bytes(&FEE_RECIPIENT);
    let declared = if neg == Neg::TooManyLeaves { 4097u32 } else { leaves.len() as u32 };
    s.u32(declared);
    for &i in &written_order {
        let mut path = sb.tree.path(i);
        if neg == Neg::BadLeafPath && i == leaves.len() - 1 {
            path[0].0[0] ^= 1;
        }
        write_path(&mut s, &path, &extra[i].1);
    }

    let net = net_id();
    let cls: Vec<ContractLeaf> = leaves
        .iter()
        .enumerate()
        .map(|(i, l)| ContractLeaf { index: i as u32, withdrawal_id: l.egress_outbox_id, recipient: l.recipient, amount: l.amount_usdc6 as u128, max_fee: l.max_fee_usdc6 as u128, claim_not_after: l.claim_not_after })
        .collect();
    let hashes: Vec<[u8; 32]> = cls.iter().map(|c| leaf_hash(SHARD, BATCH_SEQ, c)).collect();
    let root = keccak_merkle_root(&hashes);
    let total: u128 = leaves.iter().map(|l| l.amount_usdc6 as u128).sum();
    let pv = BatchPv {
        chain_id: CHAIN_ID,
        network_id_word: net,
        atm: ATM,
        shard: SHARD,
        batch_seq: BATCH_SEQ,
        prev_anchor: anchor_commit(&net, SHARD, &start),
        prev_start_height: start.start_height,
        end,
        leaf_root: root,
        leaf_count: leaves.len() as u32,
        total_amount: total,
        fee_recipient: FEE_RECIPIENT,
        status: status_out(&sb.status),
        policy_digest: policy.digest(),
    };
    let leaf_json: Vec<_> = cls
        .iter()
        .zip(hashes.iter())
        .map(|(c, h)| {
            let path = keccak_merkle_path(&hashes, c.index as usize);
            assert_eq!(keccak_root_from_path(h, c.index, &path), root);
            json!({
                "index": c.index, "withdrawalId": hx(&c.withdrawal_id), "recipient": hx(&c.recipient),
                "amount": c.amount.to_string(), "maxFee": c.max_fee.to_string(), "claimNotAfter": c.claim_not_after,
                "leafHash": hx(h), "path": path.iter().map(|p| hx(p)).collect::<Vec<_>>(),
            })
        })
        .collect();
    let json = json!({
        "kind": "withdrawal-batch", "pvVersion": 3, "sp1": "6.10.0", "genesisHash": hx(&GENESIS_HASH),
        "chainId": CHAIN_ID, "networkId": hx(&net), "atm": hx(&ATM), "shard": SHARD, "batchSeq": BATCH_SEQ,
        "hops": hops, "sameRoot": o.same_root, "prev": ep_json(&start), "prevAnchor": hx(&pv.prev_anchor), "end": ep_json(&end),
        "endAnchor": hx(&anchor_commit(&net, SHARD, &end)), "leafRoot": hx(&root), "leafCount": leaves.len(),
        "totalAmount": total.to_string(), "feeRecipient": hx(&FEE_RECIPIENT), "status": status_json(&sb.status),
        "policy": policy_json(&policy), "policyDigest": hx(&policy.digest()), "endCommittee": committee_json(&end_c),
        "leaves": leaf_json,
    });
    Case { wit: s, expected_pv: encode_batch_pv(&pv), json, kind: "batch" }
}

trait CloneHdr {
    fn clone_hdr(&self) -> BlockHeader;
}
impl CloneHdr for BlockHeader {
    fn clone_hdr(&self) -> BlockHeader {
        BlockHeader { aggregate_signature: self.aggregate_signature, ..*self }
    }
}

fn ka_header(s: &mut Wit, mode: u8, neg: Neg) {
    s.u8(0xE2);
    s.u8(if neg == Neg::OldWitnessVersion { 0x01 } else { 0x02 });
    s.bytes(&GENESIS_HASH);
    s.u8(if neg == Neg::BadMode { 0x04 } else { mode });
    s.bytes(if neg == Neg::ZeroAtm { &[0u8; 20] } else { &ATM });
}

fn build_keepalive(shards: &[u16], hops: u32, neg: Neg, o: Opt) -> Case {
    let mut s = Wit::new();
    ka_header(&mut s, 0x02, neg);
    s.u32(shards.len() as u32);
    let net = net_id();
    let mut entries = vec![];
    let mut extra_json = vec![];
    let mut order: Vec<u16> = shards.to_vec();
    if neg == Neg::KeepaliveShardOrder && order.len() >= 2 {
        order.swap(0, 1);
    }
    for &sh in &order {
        s.u16(sh);
        let (start, end, end_c) = write_chain(&mut s, sh, hops, neg, 10 + sh as u64, o);
        let blk_h = end.start_height + 20;
        let sb = status_block(sh, blk_h, end.start_time + 120, &[], neg, o);
        let h = header(sh, blk_h, 1, [0xBC; 32], sb.tree.root());
        let n = if neg == Neg::FewSigners && hops == 0 { 98 } else { 99 };
        write_attested(&mut s, &h, &h, end.epoch, end.epoch, &end_c, n);
        write_path(&mut s, &sb.tree.path(sb.status_index), &sb.status_data);
        entries.push(KeepAliveEntry { shard: sh, prev_anchor: anchor_commit(&net, sh, &start), prev_start_height: start.start_height, end, status: status_out(&sb.status), committee_unchanged: hops == 0 || o.same_root });
        extra_json.push((sh, start, end_c.pk_root, sb.status));
    }
    entries.sort_by_key(|e| e.shard);
    extra_json.sort_by_key(|p| p.0);
    let json = json!({
        "kind": "keepalive", "pvVersion": 3, "sp1": "6.10.0", "chainId": CHAIN_ID, "genesisHash": hx(&GENESIS_HASH), "networkId": hx(&net), "atm": hx(&ATM),
        "hops": hops, "sameRoot": o.same_root,
        "entries": entries.iter().zip(extra_json.iter()).map(|(e, p)| json!({"shard": e.shard, "prev": ep_json(&p.1), "prevAnchor": hx(&e.prev_anchor), "end": ep_json(&e.end),
            "endAnchor": hx(&anchor_commit(&net, e.shard, &e.end)), "status": status_json(&p.3), "committeeUnchanged": e.committee_unchanged})).collect::<Vec<_>>(),
    });
    Case { wit: s, expected_pv: encode_keepalive_pv(CHAIN_ID, &net, &ATM, &entries), json, kind: "keepalive" }
}

const NEW_SHARD: u16 = 9;

fn build_activation(hops: u32, neg: Neg) -> Case {
    let mut s = Wit::new();
    ka_header(&mut s, 0x03, neg);
    let sponsor = 0u16;
    s.u16(sponsor);
    let (start, end, end_c) = write_chain(&mut s, sponsor, hops, neg, 20, Opt::default());
    let new_c = committee(4242);
    let mut leaf = ActivationLeaf {
        new_shard: NEW_SHARD,
        sponsor_shard: sponsor,
        to: Endpoint { epoch: 1, committee_root: new_c.root, pk_root: [0; 32], start_height: end.start_height + 500, start_time: end.start_time + 3_000 },
    };
    if neg == Neg::ActSelfSponsor { leaf.new_shard = sponsor; }
    if neg == Neg::ActWrongSponsor { leaf.sponsor_shard = 1; }
    let data = leaf.encode();
    let h = header(sponsor, end.start_height + 100, 1, single_leaf_root(&leaf.key(), &data), [0; 32]);
    write_attested(&mut s, &h, &h, end.epoch, end.epoch, &end_c, 99);
    if neg == Neg::ActNonEmptyPath {
        write_path(&mut s, &[([0x12; 32], true)], &data);
    } else {
        write_path(&mut s, &[], &data);
    }
    let inc = if neg == Neg::ActRootMismatch { committee(4243) } else { committee(4242) };
    write_incoming(&mut s, &inc, if neg == Neg::ActBadPop { Some(7) } else { None });
    let net = net_id();
    let e = Endpoint { pk_root: new_c.pk_root, ..leaf.to };
    let pv = ActivatePv {
        chain_id: CHAIN_ID,
        network_id_word: net,
        atm: ATM,
        sponsor_shard: sponsor,
        sponsor_prev_anchor: anchor_commit(&net, sponsor, &start),
        sponsor_prev_start_height: start.start_height,
        shard: NEW_SHARD,
        end: e,
    };
    let json = json!({
        "kind": "activation", "pvVersion": 3, "sp1": "6.10.0", "chainId": CHAIN_ID, "genesisHash": hx(&GENESIS_HASH), "networkId": hx(&net), "atm": hx(&ATM),
        "sponsorShard": sponsor, "hops": hops, "sponsorPrev": ep_json(&start), "sponsorPrevAnchor": hx(&pv.sponsor_prev_anchor),
        "shard": NEW_SHARD, "end": ep_json(&e), "endAnchor": hx(&anchor_commit(&net, NEW_SHARD, &e)), "newCommittee": committee_json(&new_c),
    });
    Case { wit: s, expected_pv: encode_activate_pv(&pv), json, kind: "keepalive" }
}

fn hx(b: &[u8]) -> String {
    format!("0x{}", hex::encode(b))
}
fn ep_json(e: &Endpoint) -> serde_json::Value {
    json!({"epoch": e.epoch, "committeeRoot": hx(&e.committee_root), "pkRoot": hx(&e.pk_root), "startHeight": e.start_height, "startTime": e.start_time})
}
fn status_json(s: &StatusLeaf) -> serde_json::Value {
    json!({"sealedTotal": s.sealed_total.to_string(), "flags": s.flags, "height": s.height, "time": s.time})
}
fn policy_json(p: &LeafPolicy) -> serde_json::Value {
    json!({"deployedAt": p.deployed_at, "minWithdrawal": p.min_withdrawal.to_string(), "hourlyCapInitial": p.hourly_cap_initial.to_string(),
        "hourlyCapStep": p.hourly_cap_step.to_string(), "hourlyCapFinal": p.hourly_cap_final.to_string(), "claimWindow": p.claim_window})
}
/// Committee material for pause-authority tests: EIP-2537 keys and the pk Merkle path of member 0 / 128.
fn committee_json(c: &Committee) -> serde_json::Value {
    json!({"committeeRoot": hx(&c.root), "pkRoot": hx(&c.pk_root),
        "eip2537Keys": c.eip.iter().map(|k| hx(k)).collect::<Vec<_>>(),
        "pkPath0": pk_path(&c.eip, 0).iter().map(|p| hx(p)).collect::<Vec<_>>(),
        "pkPath128": pk_path(&c.eip, 128).iter().map(|p| hx(p)).collect::<Vec<_>>()})
}

// ─── driver ─────────────────────────────────────────────────────────────────

fn execute(client: &CpuProver, elf: &Elf, stdin: SP1Stdin) -> Result<(Vec<u8>, u64, std::time::Duration), String> {
    let t = Instant::now();
    match client.execute(elf.clone(), stdin).run() {
        // A guest panic does not surface as Err: the executor returns Ok with exit_code != 0 and
        // no committed public values. The on-chain SP1 PLONK / Groth16 verifiers (sp1-contracts
        // v6.1.0) reject any proof with exitCode != 0, so this counts as "no public values".
        Ok((pv, report)) if report.exit_code != 0 => Err(format!(
            "guest exit_code={} after {} cycles, {} B pv",
            report.exit_code,
            report.total_instruction_count(),
            pv.to_vec().len()
        )),
        Ok((pv, report)) => Ok((pv.to_vec(), report.total_instruction_count(), t.elapsed())),
        Err(e) => Err(format!("{e}")),
    }
}

fn save_wit(dir: Option<&String>, name: &str, c: &Case, expect: &str) {
    if let Some(d) = dir {
        std::fs::create_dir_all(d).unwrap();
        std::fs::write(format!("{d}/{name}.wit"), &c.wit.canon).unwrap();
        std::fs::write(format!("{d}/{name}.expect"), expect.to_string() + "\n").unwrap();
        std::fs::write(format!("{d}/{name}.kind"), c.kind.to_string() + "\n").unwrap();
    }
}

fn honest_cases() -> Vec<(String, Case)> {
    let mut v = vec![];
    for &hops in &[0u32, 1, 3] {
        for &n in &[1usize, 10, 50] {
            v.push((format!("batch_b{n}_h{hops}"), build_batch(n, hops, Neg::None, Opt::default())));
        }
    }
    v.push(("batch_b10_h1_sameroot".into(), build_batch(10, 1, Neg::None, Opt { same_root: true, halt: false })));
    v.push(("batch_b10_h0_halt".into(), build_batch(10, 0, Neg::None, Opt { same_root: false, halt: true })));
    v.push(("keepalive_s1_h0".into(), build_keepalive(&[3], 0, Neg::None, Opt::default())));
    v.push(("keepalive_s1_h1".into(), build_keepalive(&[3], 1, Neg::None, Opt::default())));
    v.push(("keepalive_s1_h3".into(), build_keepalive(&[3], 3, Neg::None, Opt::default())));
    v.push(("keepalive_s3_h1".into(), build_keepalive(&[0, 3, 39], 1, Neg::None, Opt::default())));
    v.push(("keepalive_s1_h1_sameroot".into(), build_keepalive(&[3], 1, Neg::None, Opt { same_root: true, halt: false })));
    v.push(("keepalive_s1_h0_halt".into(), build_keepalive(&[3], 0, Neg::None, Opt { same_root: false, halt: true })));
    v.push(("activation_h0".into(), build_activation(0, Neg::None)));
    v.push(("activation_h1".into(), build_activation(1, Neg::None)));
    v
}

fn negative_cases() -> Vec<(&'static str, Case)> {
    let d = Opt::default();
    let sr = Opt { same_root: true, halt: false };
    vec![
        ("few_signers_batch_h0", build_batch(10, 0, Neg::FewSigners, d)),
        ("few_signers_hop_h1", build_batch(10, 1, Neg::FewSigners, d)),
        ("broken_chain_h3", build_batch(10, 3, Neg::BrokenChain, d)),
        ("span_exceeded_h1", build_batch(10, 1, Neg::SpanExceeded, d)),
        ("span_exceeded_sameroot_h1", build_batch(10, 1, Neg::SpanExceeded, sr)),
        ("span_exceeded_h3", build_batch(10, 3, Neg::SpanExceeded, d)),
        ("bad_leaf_path", build_batch(10, 0, Neg::BadLeafPath, d)),
        ("start_root_mismatch", build_batch(10, 1, Neg::StartRootMismatch, d)),
        ("too_many_leaves", build_batch(10, 0, Neg::TooManyLeaves, d)),
        ("non_ascending_leaves", build_batch(10, 0, Neg::NonAscendingLeaves, d)),
        ("max_fee_not_below_amount", build_batch(10, 0, Neg::MaxFeeNotBelowAmount, d)),
        ("wrong_attestation_epoch", build_batch(10, 1, Neg::WrongAttestationEpoch, d)),
        ("forged_burn_root", build_batch(10, 0, Neg::ForgedBurnRoot, d)),
        ("amount_below_min", build_batch(10, 0, Neg::AmountBelowMin, d)),
        ("amount_above_cap", build_batch(10, 0, Neg::AmountAboveCap, d)),
        ("leaf_expired", build_batch(10, 0, Neg::LeafExpired, d)),
        ("leaf_far_future", build_batch(10, 0, Neg::LeafFarFuture, d)),
        ("leaf_v1_format", build_batch(10, 0, Neg::LeafV1Format, d)),
        ("status_wrong_shard", build_batch(10, 0, Neg::StatusWrongShard, d)),
        ("status_future_height", build_batch(10, 0, Neg::StatusFutureHeight, d)),
        ("status_reserved_flag", build_batch(10, 0, Neg::StatusReservedFlag, d)),
        ("status_forged_total", build_batch(10, 0, Neg::StatusForgedTotal, d)),
        ("policy_init_above_final", build_batch(10, 0, Neg::PolicyInitAboveFinal, d)),
        ("batch_old_witness_version", build_batch(10, 0, Neg::OldWitnessVersion, d)),
        ("batch_zero_atm", build_batch(10, 0, Neg::ZeroAtm, d)),
        ("sameroot_no_epoch_advance", build_batch(10, 1, Neg::SameRootNoEpochAdvance, sr)),
        ("sameroot_keys_swapped", build_batch(10, 1, Neg::SameRootKeysSwapped, sr)),
        ("hop_bad_pop", build_batch(10, 1, Neg::HopBadPop, d)),
        ("keepalive_shard_order", build_keepalive(&[3, 5], 0, Neg::KeepaliveShardOrder, d)),
        ("keepalive_few_signers_h0", build_keepalive(&[3], 0, Neg::FewSigners, d)),
        ("keepalive_few_signers_hop", build_keepalive(&[3], 1, Neg::FewSigners, d)),
        ("keepalive_span", build_keepalive(&[3], 1, Neg::SpanExceeded, d)),
        ("keepalive_status_forged", build_keepalive(&[3], 0, Neg::StatusForgedTotal, d)),
        ("keepalive_bad_mode", build_keepalive(&[3], 0, Neg::BadMode, d)),
        ("keepalive_old_witness_version", build_keepalive(&[3], 0, Neg::OldWitnessVersion, d)),
        ("keepalive_zero_atm", build_keepalive(&[3], 0, Neg::ZeroAtm, d)),
        ("activation_self_sponsor", build_activation(0, Neg::ActSelfSponsor)),
        ("activation_wrong_sponsor", build_activation(0, Neg::ActWrongSponsor)),
        ("activation_bad_pop", build_activation(0, Neg::ActBadPop)),
        ("activation_root_mismatch", build_activation(0, Neg::ActRootMismatch)),
        ("activation_nonempty_path", build_activation(0, Neg::ActNonEmptyPath)),
    ]
}

fn main() {
    let args: Vec<String> = std::env::args().collect();
    let mode = args.get(1).expect("mode").as_str();
    let client: CpuProver = ProverClient::builder().cpu().build();
    let elf_for = |kind: &str, wb: &Elf, ka: &Elf| -> Elf { if kind == "batch" { wb.clone() } else { ka.clone() } };
    match mode {
        "matrix" => {
            let wb = Elf::from(std::fs::read(&args[2]).unwrap());
            let ka = Elf::from(std::fs::read(&args[3]).unwrap());
            let out = &args[4];
            let wit = args.get(5);
            std::fs::create_dir_all(out).unwrap();
            println!("case,cycles,exec_ms,pv_len,pv_matches_host");
            for (name, c) in honest_cases() {
                let elf = elf_for(c.kind, &wb, &ka);
                let (pv, cyc, d) = execute(&client, &elf, c.wit.sp1.clone()).unwrap_or_else(|e| panic!("honest {name} must execute: {e}"));
                let ok = pv == c.expected_pv;
                println!("{name},{cyc},{},{},{ok}", d.as_millis(), pv.len());
                assert!(ok, "guest PV != host PV for {name}");
                let sub = if c.kind == "batch" { "withdrawal-batch" } else { "keepalive" };
                let dir = format!("{out}/{sub}");
                std::fs::create_dir_all(&dir).unwrap();
                std::fs::write(format!("{dir}/{name}.pv.hex"), hex::encode(&pv) + "\n").unwrap();
                std::fs::write(format!("{dir}/{name}.json"), serde_json::to_string_pretty(&c.json).unwrap() + "\n").unwrap();
                save_wit(wit, &name, &c, &format!("pv {}", hex::encode(&pv)));
            }
        }
        "negative" => {
            let wb = Elf::from(std::fs::read(&args[2]).unwrap());
            let ka = Elf::from(std::fs::read(&args[3]).unwrap());
            let wit = args.get(4);
            let mut all = true;
            for (name, c) in negative_cases() {
                let elf = elf_for(c.kind, &wb, &ka);
                let r = execute(&client, &elf, c.wit.sp1.clone());
                save_wit(wit, &format!("neg_{name}"), &c, "reject");
                match r {
                    Ok((pv, cyc, _)) => {
                        all = false;
                        println!("FAIL {name}: guest produced {} B public values ({cyc} cycles)", pv.len());
                    }
                    Err(e) => println!("ok   {name}: rejected ({})", e.lines().next().unwrap_or("").chars().take(160).collect::<String>()),
                }
            }
            let net = net_id();
            let c = committee(1);
            let a = Endpoint { epoch: 101, committee_root: c.root, pk_root: c.pk_root, start_height: 1_000_000, start_time: 1_790_000_000 };
            assert_ne!(anchor_commit(&net, SHARD, &a), anchor_commit(&net, SHARD, &Endpoint { start_height: 1_000_001, ..a }));
            assert_ne!(anchor_commit(&net, SHARD, &a), anchor_commit(&net, SHARD, &Endpoint { pk_root: [0; 32], ..a }));
            println!("ok   prev_anchor_binds_start_endpoint_incl_pk_root (host)");
            assert!(all, "some negative case produced public values");
        }
        "mutate" => {
            // Byte-level differential corpus: flip one byte of the canonical stream of a 0-hop
            // case, replay into SP1 frames, record SP1's outcome; the RISC Zero host must agree.
            let wb = Elf::from(std::fs::read(&args[2]).unwrap());
            let ka = Elf::from(std::fs::read(&args[3]).unwrap());
            let dir = args[4].clone();
            let per: usize = args[5].parse().unwrap();
            std::fs::create_dir_all(&dir).unwrap();
            let base = vec![
                ("batch_b10_h0", build_batch(10, 0, Neg::None, Opt::default())),
                ("keepalive_s1_h0", build_keepalive(&[3], 0, Neg::None, Opt::default())),
            ];
            println!("case,pos,outcome");
            for (bname, c) in base {
                let elf = elf_for(c.kind, &wb, &ka);
                let n = c.wit.canon.len();
                let mut seed = 0x9E3779B97F4A7C15u64 ^ n as u64;
                for k in 0..per {
                    seed ^= seed << 13; seed ^= seed >> 7; seed ^= seed << 17;
                    let pos = (seed % n as u64) as usize;
                    let mut m = c.wit.canon.clone();
                    m[pos] ^= 1u8 << (k % 8);
                    let st = sp1_from(&c.wit.frames, &m);
                    let outcome = match execute(&client, &elf, st) {
                        Ok((pv, _, _)) => format!("pv {}", hex::encode(&pv)),
                        Err(_) => "reject".to_string(),
                    };
                    let name = format!("mut_{bname}_{k:03}_p{pos}");
                    std::fs::write(format!("{dir}/{name}.wit"), &m).unwrap();
                    std::fs::write(format!("{dir}/{name}.expect"), outcome.clone() + "\n").unwrap();
                    std::fs::write(format!("{dir}/{name}.kind"), c.kind.to_string() + "\n").unwrap();
                    let o = if outcome == "reject" { "reject".into() } else if outcome == format!("pv {}", hex::encode(&c.expected_pv)) { "accept_same_pv".to_string() } else { "accept_other_pv".to_string() };
                    println!("{bname},{pos},{o}");
                }
            }
        }
        "prove" => {
            let wb = Elf::from(std::fs::read(&args[2]).unwrap());
            let n: usize = args[3].parse().unwrap();
            let hops: u32 = args[4].parse().unwrap();
            let out = &args[5];
            let plonk = args.get(6).map(|s| s == "plonk").unwrap_or(false);
            std::fs::create_dir_all(out).unwrap();
            let b = build_batch(n, hops, Neg::None, Opt::default());
            let (_, cyc, _) = execute(&client, &wb, b.wit.sp1.clone()).unwrap();
            eprintln!("cycles={cyc}");
            let pk = client.setup(wb).unwrap();
            let p = client.prove(&pk, b.wit.sp1.clone()).compressed().run().unwrap();
            client.verify(&p, pk.verifying_key(), None).expect("verify compressed");
            assert_eq!(p.public_values.to_vec(), b.expected_pv);
            if plonk {
                let pp = client.prove(&pk, b.wit.sp1).plonk().run().unwrap();
                client.verify(&pp, pk.verifying_key(), None).expect("verify plonk");
                std::fs::write(format!("{out}/batch_b{n}_h{hops}.plonk.calldata.hex"), hex::encode(pp.bytes())).unwrap();
            }
            std::fs::write(format!("{out}/vkey.txt"), pk.verifying_key().bytes32() + "\n").unwrap();
        }
        "prove-canon" => {
            let elf = Elf::from(std::fs::read(&args[2]).unwrap());
            let canon = std::fs::read(&args[3]).unwrap();
            let frames: Vec<Frame> = std::fs::read_to_string(&args[4])
                .unwrap()
                .lines()
                .filter(|l| !l.trim().is_empty())
                .map(|l| match l.trim() {
                    "u8" => Frame::U8,
                    "u16" => Frame::U16,
                    "u32" => Frame::U32,
                    "u64" => Frame::U64,
                    "bool" => Frame::Bool,
                    t => Frame::Slice(t.strip_prefix('s').and_then(|n| n.parse().ok()).unwrap_or_else(|| panic!("bad frame token {t}"))),
                })
                .collect();
            let out = &args[5];
            let mode = args.get(6).map(String::as_str).unwrap_or("execute");
            assert!(matches!(mode, "execute" | "compressed" | "plonk"), "mode must be execute|compressed|plonk");
            std::fs::create_dir_all(out).unwrap();
            let st = sp1_from(&frames, &canon);
            let (pv, cyc, d) = execute(&client, &elf, st.clone()).unwrap_or_else(|e| panic!("guest rejected the witness: {e}"));
            eprintln!("cycles={cyc} exec_ms={} pv={}B", d.as_millis(), pv.len());
            std::fs::write(format!("{out}/pv.hex"), hex::encode(&pv) + "\n").unwrap();
            if mode != "execute" {
                let pk = client.setup(elf).unwrap();
                let p = if mode == "plonk" { client.prove(&pk, st).plonk().run() } else { client.prove(&pk, st).compressed().run() }.unwrap();
                client.verify(&p, pk.verifying_key(), None).expect("verify");
                assert_eq!(p.public_values.to_vec(), pv, "proof PV != executor PV");
                if mode == "plonk" {
                    std::fs::write(format!("{out}/plonk.hex"), hex::encode(p.bytes()) + "\n").unwrap();
                }
                std::fs::write(format!("{out}/vkey.txt"), pk.verifying_key().bytes32() + "\n").unwrap();
            }
        }
        "vkey" => {
            for a in &args[2..] {
                let pk = client.setup(Elf::from(std::fs::read(a).unwrap())).unwrap();
                println!("{a} {}", pk.verifying_key().bytes32());
            }
        }
        _ => panic!("unknown mode"),
    }
}
