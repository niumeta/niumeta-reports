//! NiuMeta -> Ethereum outbound proofs: witness parser, complete rule set and public-value
//! encoders, implemented from P3-A §10 (§10.1–§10.11) only.
//!
//! Independent of the SP1 implementation (D-26 / D-23). BLS12-381 is supplied by the caller
//! through [`Bls`] so this crate stays pure and host-testable; the RISC Zero guests plug in the
//! accelerated zkcrypto fork.
//!
//! Every rule violation returns `Err`; the guests turn that into a panic (no receipt).

use sha3::{Digest, Keccak256};

/// Compile-time chain id (mainnet 1). §10.1 word 2.
pub const CHAIN_ID: u64 = 1;
const _: () = assert!(CHAIN_ID != 0);

/// §10.1 `PV_VERSION`.
pub const PV_VERSION: u8 = 0x03;
pub const MODE_BATCH: u8 = 0x01;
pub const MODE_KEEPALIVE: u8 = 0x02;
pub const MODE_ACTIVATE: u8 = 0x03;

pub const COMMITTEE: usize = 129;
pub const QUORUM: u32 = 99;
pub const MAX_HOPS: u32 = 256;
pub const MAX_SPAN: u64 = 201_600;
pub const MAX_SHARD: u16 = 39;
pub const MAX_LEAVES: u32 = 4096;
pub const MAX_PROOF_NODES: u32 = 32;
pub const MAX_KEEPALIVE_COUNT: u32 = 40;
pub const SECS_PER_DAY: u64 = 86_400;

pub const HEADER_LEN: usize = 553;

pub const BRIDGE_DST: &[u8] = b"NIUMETA_BRIDGE_WITNESS_V3_20260415_BLS_SIG";
pub const POP_DST: &[u8] = b"NIUMETA_CHAIN_20260415_BLS_SIG_PROTOCOL_V1";
pub const POP_PREFIX: &[u8] = b"NIUMETA_POP_V1";

pub type Key = [u8; 48];
pub type B32 = [u8; 32];
pub type Res<T> = Result<T, &'static str>;

/// BLS12-381 operations (min-pk) required by the rule set.
pub trait Bls {
    /// Strict compressed G1 decode (compression bit 1, x < p, on curve), **no** subgroup check,
    /// infinity rejected. Returns the 96 B uncompressed big-endian `x ‖ y`.
    fn g1_on_curve_uncompressed(pk: &Key) -> Option<[u8; 96]>;
    /// Bridge-witness aggregate: signer keys strict-decoded without subgroup check (infinity
    /// rejected), signature strict-decoded with G2 subgroup check (infinity rejected),
    /// `e(Σ pk, H(msg)) == e(g1, sig)` with DST [`BRIDGE_DST`].
    fn verify_bridge_aggregate(pks: &[Key], msg: &[u8], sig: &[u8; 96]) -> bool;
    /// PoP: pk G1 subgroup-checked, pop G2 subgroup-checked, both non-infinity,
    /// `e(pk, H("NIUMETA_POP_V1" ‖ principal)) == e(g1, pop)` with DST [`POP_DST`].
    fn verify_pop(pk: &Key, principal: &B32, pop: &[u8; 96]) -> bool;
}

// ---------------------------------------------------------------------------------------------
// Hashing / ABI words
// ---------------------------------------------------------------------------------------------

pub fn keccak(data: &[u8]) -> B32 {
    let mut h = Keccak256::new();
    h.update(data);
    h.finalize().into()
}

pub fn blake3_of(parts: &[&[u8]]) -> B32 {
    let mut h = blake3::Hasher::new();
    for p in parts {
        h.update(p);
    }
    *h.finalize().as_bytes()
}

pub fn w_u128(v: u128) -> B32 {
    let mut w = [0u8; 32];
    w[16..].copy_from_slice(&v.to_be_bytes());
    w
}
pub fn w_u64(v: u64) -> B32 {
    w_u128(v as u128)
}
pub fn w_addr(a: &[u8; 20]) -> B32 {
    let mut w = [0u8; 32];
    w[12..].copy_from_slice(a);
    w
}

fn keccak_words(words: &[B32]) -> B32 {
    let mut h = Keccak256::new();
    for w in words {
        h.update(w);
    }
    h.finalize().into()
}

pub fn tag_batch() -> B32 {
    keccak(b"NiuMeta_EthWithdrawBatch_v3")
}
pub fn tag_keepalive() -> B32 {
    keccak(b"NiuMeta_EthAnchorKeepAlive_v3")
}
pub fn tag_activate() -> B32 {
    keccak(b"NiuMeta_EthShardActivate_v2")
}

/// §10.1 word 3: `keccak256("NiuMeta" ‖ genesis_hash)`.
pub fn network_id(genesis: &B32) -> B32 {
    let mut b = Vec::with_capacity(39);
    b.extend_from_slice(b"NiuMeta");
    b.extend_from_slice(genesis);
    keccak(&b)
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct Endpoint {
    pub epoch: u64,
    pub committee_root: B32,
    pub pk_root: B32,
    pub start_height: u64,
    pub start_time: u64,
}

/// §10.2 anchor commitment v2:
/// `keccak256(abi.encode(TAG, networkId, uint16 shard, uint64 epoch, committeeRoot, pkRoot,
/// uint64 startHeight, uint64 startTime))`.
pub fn anchor_commit(net: &B32, shard: u16, e: &Endpoint) -> B32 {
    keccak_words(&[
        keccak(b"NiuMeta_EthWithdrawAnchor_v2"),
        *net,
        w_u64(shard as u64),
        w_u64(e.epoch),
        e.committee_root,
        e.pk_root,
        w_u64(e.start_height),
        w_u64(e.start_time),
    ])
}

/// §10.2 `pk_root` from 129 uncompressed (96 B BE `x ‖ y`) keys in canonical order.
pub fn pk_root_from_uncompressed(keys: &[[u8; 96]]) -> B32 {
    assert_eq!(keys.len(), COMMITTEE);
    let mut level: Vec<B32> = Vec::with_capacity(256);
    for k in keys {
        let mut e = [0u8; 128];
        e[16..64].copy_from_slice(&k[..48]);
        e[80..128].copy_from_slice(&k[48..]);
        level.push(keccak(&e));
    }
    level.resize(256, [0u8; 32]);
    while level.len() > 1 {
        level = level.chunks(2).map(|p| keccak_words(&[p[0], p[1]])).collect();
    }
    level[0]
}

pub fn pk_root<B: Bls>(keys: &[Key]) -> Res<B32> {
    let mut un = Vec::with_capacity(COMMITTEE);
    for k in keys {
        un.push(B::g1_on_curve_uncompressed(k).ok_or("pk_root: key not a valid G1 point")?);
    }
    Ok(pk_root_from_uncompressed(&un))
}

/// `BLAKE3(keys[0] ‖ … ‖ keys[128])`.
pub fn committee_root(keys: &[Key]) -> B32 {
    let mut h = blake3::Hasher::new();
    for k in keys {
        h.update(k);
    }
    *h.finalize().as_bytes()
}

pub fn is_canonical(keys: &[Key]) -> bool {
    keys.len() == COMMITTEE && keys.windows(2).all(|w| w[0] < w[1])
}

/// §10.6 `leafHashOf` v2.
#[allow(clippy::too_many_arguments)]
pub fn leaf_hash(
    shard: u16,
    batch_seq: u64,
    index: u32,
    id: &B32,
    recipient: &[u8; 20],
    amount: u64,
    max_fee: u64,
    claim_not_after: u64,
) -> B32 {
    keccak_words(&[
        keccak(b"NiuMeta_EthWithdrawLeaf_v2"),
        w_u64(shard as u64),
        w_u64(batch_seq),
        w_u64(index as u64),
        *id,
        w_addr(recipient),
        w_u64(amount),
        w_u64(max_fee),
        w_u64(claim_not_after),
    ])
}

/// Batch leaf tree (P1-B §1): depth ⌈log₂ n⌉, width 2^depth, padding leaves 0,
/// node = keccak(left ‖ right) positional; n = 1 ⇒ root = leaf.
pub fn leaf_root(leaves: &[B32]) -> B32 {
    assert!(!leaves.is_empty());
    let mut width = 1usize;
    while width < leaves.len() {
        width <<= 1;
    }
    let mut level = leaves.to_vec();
    level.resize(width, [0u8; 32]);
    while level.len() > 1 {
        level = level.chunks(2).map(|p| keccak_words(&[p[0], p[1]])).collect();
    }
    level[0]
}

// ---------------------------------------------------------------------------------------------
// Policy (§10.8)
// ---------------------------------------------------------------------------------------------

#[derive(Clone, Copy, Debug)]
pub struct Policy {
    pub deployed_at: u64,
    pub min_withdrawal: u64,
    pub cap_initial: u64,
    pub cap_step: u64,
    pub cap_final: u64,
    pub claim_window: u64,
}

impl Policy {
    pub fn check(&self) -> Res<()> {
        if self.cap_initial > self.cap_final {
            return Err("policy: hourlyCapInitial > hourlyCapFinal");
        }
        if self.min_withdrawal < 1 {
            return Err("policy: minWithdrawal < 1");
        }
        if self.claim_window < 1 {
            return Err("policy: claimWindow < 1");
        }
        Ok(())
    }

    /// `d = t ≥ deployedAt ? (t − deployedAt)/86400 : 0`;
    /// `cap = min(init + step × max(d − 1, 0), final)` (exact integer arithmetic).
    pub fn cap(&self, t: u64) -> u128 {
        let d = if t >= self.deployed_at { (t - self.deployed_at) / SECS_PER_DAY } else { 0 };
        let k = d.saturating_sub(1) as u128;
        let c = self.cap_initial as u128 + self.cap_step as u128 * k;
        core::cmp::min(c, self.cap_final as u128)
    }

    pub fn digest(&self) -> B32 {
        keccak_words(&[
            keccak(b"NiuMeta_EthLeafPolicy_v1"),
            w_u64(self.deployed_at),
            w_u64(self.min_withdrawal),
            w_u64(self.cap_initial),
            w_u64(self.cap_step),
            w_u64(self.cap_final),
            w_u64(self.claim_window),
        ])
    }
}

// ---------------------------------------------------------------------------------------------
// Byte reader (§10.11: tight LE fixed-width, bool 0/1, no trailing bytes)
// ---------------------------------------------------------------------------------------------

pub struct Reader<'a> {
    buf: &'a [u8],
    pos: usize,
}

impl<'a> Reader<'a> {
    pub fn new(buf: &'a [u8]) -> Self {
        Reader { buf, pos: 0 }
    }
    pub fn bytes(&mut self, n: usize) -> Res<&'a [u8]> {
        let end = self.pos.checked_add(n).ok_or("read: overflow")?;
        if end > self.buf.len() {
            return Err("read: out of bounds");
        }
        let s = &self.buf[self.pos..end];
        self.pos = end;
        Ok(s)
    }
    pub fn arr<const N: usize>(&mut self) -> Res<[u8; N]> {
        let mut a = [0u8; N];
        a.copy_from_slice(self.bytes(N)?);
        Ok(a)
    }
    pub fn u8(&mut self) -> Res<u8> {
        Ok(self.arr::<1>()?[0])
    }
    pub fn u16(&mut self) -> Res<u16> {
        Ok(u16::from_le_bytes(self.arr()?))
    }
    pub fn u32(&mut self) -> Res<u32> {
        Ok(u32::from_le_bytes(self.arr()?))
    }
    pub fn u64(&mut self) -> Res<u64> {
        Ok(u64::from_le_bytes(self.arr()?))
    }
    pub fn boolean(&mut self) -> Res<bool> {
        match self.u8()? {
            0 => Ok(false),
            1 => Ok(true),
            _ => Err("read: bool not 0/1"),
        }
    }
    pub fn finish(&self) -> Res<()> {
        if self.pos != self.buf.len() {
            return Err("read: trailing bytes");
        }
        Ok(())
    }
}

fn le_u16(b: &[u8]) -> u16 {
    u16::from_le_bytes([b[0], b[1]])
}
fn le_u64(b: &[u8]) -> u64 {
    let mut a = [0u8; 8];
    a.copy_from_slice(&b[..8]);
    u64::from_le_bytes(a)
}
fn b32(b: &[u8]) -> B32 {
    let mut a = [0u8; 32];
    a.copy_from_slice(&b[..32]);
    a
}
fn is_zero(b: &[u8]) -> bool {
    b.iter().all(|&x| x == 0)
}

// ---------------------------------------------------------------------------------------------
// Basic objects (§10.11)
// ---------------------------------------------------------------------------------------------

/// The signed subset of `Header`; every other field is read and discarded.
#[derive(Clone, Copy, Debug)]
pub struct SignedHeader {
    pub height: u64,
    pub state_root: B32,
    pub shard_id: u8,
    pub burn_egress_root: B32,
}

pub fn read_header(r: &mut Reader) -> Res<SignedHeader> {
    let height = r.u64()?;
    let _parent_hash = r.bytes(32)?;
    let state_root = r.arr::<32>()?;
    let _transactions_root = r.bytes(32)?;
    let _timestamp = r.u64()?; // never used (§10.7 / §10.11)
    let shard_id = r.u8()?;
    let _cross_shard_receipts_root = r.bytes(32)?;
    let _cross_shard_claims_root = r.bytes(32)?;
    let _validator_set_id = r.u64()?;
    let _members_root = r.bytes(32)?;
    let _shard_ring_version = r.u32()?;
    let _kyc_status_root = r.bytes(32)?;
    let burn_egress_root = r.arr::<32>()?;
    let _depin_legacy_lock_root = r.bytes(32)?;
    let _pending_lock_root = r.bytes(32)?;
    let _roster_commit_root = r.bytes(32)?;
    let _replica_ring_root = r.bytes(32)?;
    let _replica_ring_epoch = r.u64()?;
    let _replica_ring_leaf_count = r.u32()?;
    let _constitution_hash = r.bytes(32)?;
    let _aggregate_signature = r.bytes(96)?;
    Ok(SignedHeader { height, state_root, shard_id, burn_egress_root })
}

pub fn bridge_message(net: &B32, h: &SignedHeader, epoch_index: u64) -> B32 {
    let mut m = Vec::with_capacity(1 + 32 + 24 + 32 + 8 + 1 + 8 + 32);
    m.push(0x11);
    m.extend_from_slice(net);
    m.extend_from_slice(b"NiuMeta_BridgeWitness_v3");
    m.extend_from_slice(&h.state_root);
    m.extend_from_slice(&h.height.to_le_bytes());
    m.push(h.shard_id);
    m.extend_from_slice(&epoch_index.to_le_bytes());
    m.extend_from_slice(&h.burn_egress_root);
    *blake3::hash(&m).as_bytes()
}

/// `Attested(shard, cur, keys)`.
pub fn read_attested<B: Bls>(
    r: &mut Reader,
    net: &B32,
    shard: u16,
    cur: &Endpoint,
    keys: &[Key],
) -> Res<SignedHeader> {
    let h = read_header(r)?;
    let sig = r.arr::<96>()?;
    let bitfield = r.arr::<33>()?;
    let epoch_index = r.u64()?;
    let reserved = r.arr::<16>()?;
    let signer_count = r.u32()?;
    if signer_count as usize > COMMITTEE {
        return Err("attested: signer_count > 129");
    }
    let mut signers: Vec<Key> = Vec::with_capacity(signer_count as usize);
    for _ in 0..signer_count {
        signers.push(r.arr::<48>()?);
    }

    if h.height == 0 {
        return Err("attested: height == 0");
    }
    if h.shard_id as u16 != shard {
        return Err("attested: shard_id mismatch");
    }
    if h.height < cur.start_height {
        return Err("attested: height < start_height");
    }
    if !is_zero(&reserved) {
        return Err("attested: reserved not zero");
    }
    if bitfield[16] & 0xFE != 0 || !is_zero(&bitfield[17..33]) {
        return Err("attested: bitfield bits >= 129 set");
    }
    if epoch_index != cur.epoch {
        return Err("attested: epoch_index mismatch");
    }
    let mut expected: Vec<Key> = Vec::with_capacity(COMMITTEE);
    for i in 0..COMMITTEE {
        if (bitfield[i / 8] >> (i % 8)) & 1 == 1 {
            expected.push(keys[i]);
        }
    }
    let pop = expected.len() as u32;
    if expected != signers {
        return Err("attested: signer list != bitfield-selected keys");
    }
    if pop < QUORUM || pop != signer_count {
        return Err("attested: popcount < 99 or != signer_count");
    }
    let msg = bridge_message(net, &h, epoch_index);
    if !B::verify_bridge_aggregate(&signers, &msg, &sig) {
        return Err("attested: aggregate signature invalid");
    }
    Ok(h)
}

pub struct StateProof {
    pub nodes: Vec<(B32, bool)>,
    pub leaf: Vec<u8>,
}

pub fn read_state_proof(r: &mut Reader, min: u32, len: u32) -> Res<StateProof> {
    let node_count = r.u32()?;
    if node_count < min || node_count > MAX_PROOF_NODES {
        return Err("state proof: node_count out of range");
    }
    let mut nodes = Vec::with_capacity(node_count as usize);
    for _ in 0..node_count {
        let sib = r.arr::<32>()?;
        let is_left = r.boolean()?;
        nodes.push((sib, is_left));
    }
    let leaf_len = r.u32()?;
    if leaf_len != len {
        return Err("state proof: leaf_len mismatch");
    }
    let leaf = r.bytes(len as usize)?.to_vec();
    Ok(StateProof { nodes, leaf })
}

impl StateProof {
    pub fn open(&self, key: &B32) -> B32 {
        let mut h = blake3_of(&[&[0x00], key, &self.leaf]);
        for (sib, is_left) in &self.nodes {
            h = if *is_left { blake3_of(&[&[0x01], &h, sib]) } else { blake3_of(&[&[0x01], sib, &h]) };
        }
        h
    }
}

fn read_keys(r: &mut Reader) -> Res<Vec<Key>> {
    let mut v = Vec::with_capacity(COMMITTEE);
    for _ in 0..COMMITTEE {
        v.push(r.arr::<48>()?);
    }
    Ok(v)
}

/// `129 × (pk ‖ principal ‖ pop)`: canonical, every PoP verified, root returned.
fn read_new_committee<B: Bls>(r: &mut Reader) -> Res<(Vec<Key>, B32)> {
    let mut keys = Vec::with_capacity(COMMITTEE);
    let mut rest = Vec::with_capacity(COMMITTEE);
    for _ in 0..COMMITTEE {
        let pk = r.arr::<48>()?;
        let principal = r.arr::<32>()?;
        let pop = r.arr::<96>()?;
        keys.push(pk);
        rest.push((principal, pop));
    }
    if !is_canonical(&keys) {
        return Err("committee: keys not strictly ascending");
    }
    for (pk, (principal, pop)) in keys.iter().zip(rest.iter()) {
        if !B::verify_pop(pk, principal, pop) {
            return Err("committee: PoP invalid");
        }
    }
    let root = committee_root(&keys);
    Ok((keys, root))
}

pub fn handoff_key(shard: u16, to_epoch: u64) -> B32 {
    blake3_of(&[b"NiuMeta_EthCommitteeHandoff_v1", &shard.to_le_bytes(), &to_epoch.to_le_bytes()])
}
pub fn status_key(shard: u16) -> B32 {
    blake3_of(&[b"NiuMeta_EthEgressState_v1", &shard.to_le_bytes()])
}
pub fn egress_key(id: &B32) -> B32 {
    blake3_of(&[b"NiuMeta_BurnEgressEth_v2", id])
}
pub fn activate_key(new_shard: u16) -> B32 {
    blake3_of(&[b"NiuMeta_EthShardActivate_v1", &new_shard.to_le_bytes()])
}

/// Chain result: start / end endpoints (with `pk_root`) and the end committee keys.
pub struct ChainOut {
    pub start: Endpoint,
    pub end: Endpoint,
    pub end_keys: Vec<Key>,
    /// §10.4 +11: every hop had `to_root == from_root` (true for 0 hops).
    pub committee_unchanged: bool,
}

/// `Chain(shard, min_hops)`.
pub fn read_chain<B: Bls>(r: &mut Reader, net: &B32, shard: u16, min_hops: u32) -> Res<ChainOut> {
    let epoch = r.u64()?;
    let root = r.arr::<32>()?;
    let start_height = r.u64()?;
    let start_time = r.u64()?;
    let start_keys = read_keys(r)?;
    if is_zero(&root) {
        return Err("chain: start root zero");
    }
    if !is_canonical(&start_keys) {
        return Err("chain: start keys not canonical");
    }
    if committee_root(&start_keys) != root {
        return Err("chain: start committee_root mismatch");
    }
    let start_pk_root = pk_root::<B>(&start_keys)?;
    let start = Endpoint { epoch, committee_root: root, pk_root: start_pk_root, start_height, start_time };

    let hops = r.u32()?;
    if hops < min_hops || hops > MAX_HOPS {
        return Err("chain: hop count out of range");
    }
    let mut cur = start;
    let mut keys = start_keys;
    let mut committee_unchanged = true;
    for _ in 0..hops {
        let h = read_attested::<B>(r, net, shard, &cur, &keys)?;
        let p = read_state_proof(r, 0, 99)?;
        if !p.nodes.is_empty() {
            return Err("hop: handoff proof path not empty");
        }
        let l = &p.leaf;
        if l[0] != 0x01 {
            return Err("hop: handoff leaf version");
        }
        let leaf_shard = le_u16(&l[1..3]);
        let from_epoch = le_u64(&l[3..11]);
        let from_root = b32(&l[11..43]);
        let to_epoch = le_u64(&l[43..51]);
        let to_root = b32(&l[51..83]);
        let to_start_height = le_u64(&l[83..91]);
        let to_start_time = le_u64(&l[91..99]);
        if p.open(&handoff_key(leaf_shard, to_epoch)) != h.state_root {
            return Err("hop: handoff leaf does not open to state_root");
        }
        // check_transition (§10.9; to_root == from_root allowed)
        if leaf_shard != shard {
            return Err("hop: leaf shard mismatch");
        }
        if from_epoch != cur.epoch || from_root != cur.committee_root {
            return Err("hop: from_* != current endpoint");
        }
        if to_epoch <= cur.epoch {
            return Err("hop: to_epoch not increasing");
        }
        if is_zero(&to_root) {
            return Err("hop: to_root zero");
        }
        if to_start_height <= cur.start_height {
            return Err("hop: to_start_height not increasing");
        }
        if to_start_time == 0 || to_start_time < cur.start_time {
            return Err("hop: to_start_time zero or regressing");
        }
        let (new_keys, new_root) = read_new_committee::<B>(r)?;
        if new_root != to_root {
            return Err("hop: new committee root != to_root");
        }
        if to_root != from_root {
            committee_unchanged = false;
        }
        cur = Endpoint {
            epoch: to_epoch,
            committee_root: to_root,
            pk_root: [0u8; 32],
            start_height: to_start_height,
            start_time: to_start_time,
        };
        keys = new_keys;
    }
    if cur.start_height < start.start_height || cur.start_height - start.start_height > MAX_SPAN {
        return Err("chain: span > 201600");
    }
    cur.pk_root = if hops == 0 { start.pk_root } else { pk_root::<B>(&keys)? };
    Ok(ChainOut { start, end: cur, end_keys: keys, committee_unchanged })
}

#[derive(Clone, Copy, Debug)]
pub struct Status {
    pub height: u64,
    pub time: u64,
    pub sealed_total: u128,
    pub flags: u8,
}

/// `Status(header, shard)` = `StateProof(0, 36)` + §10.7 rules.
pub fn read_status(r: &mut Reader, h: &SignedHeader, shard: u16) -> Res<Status> {
    let p = read_state_proof(r, 0, 36)?;
    let l = &p.leaf;
    if l[0] != 0x01 {
        return Err("status: version");
    }
    let leaf_shard = le_u16(&l[1..3]);
    let height = le_u64(&l[3..11]);
    let time = le_u64(&l[11..19]);
    let mut s = [0u8; 16];
    s.copy_from_slice(&l[19..35]);
    let sealed_total = u128::from_le_bytes(s);
    let flags = l[35];
    if flags & 0xFE != 0 {
        return Err("status: reserved flag bits set");
    }
    if time == 0 {
        return Err("status: time zero");
    }
    if leaf_shard != shard {
        return Err("status: shard mismatch");
    }
    if height > h.height {
        return Err("status: height > signed header height");
    }
    if p.open(&status_key(shard)) != h.burn_egress_root {
        return Err("status: does not open to burn_egress_root");
    }
    Ok(Status { height, time, sealed_total, flags })
}

fn read_policy(r: &mut Reader) -> Res<Policy> {
    let p = Policy {
        deployed_at: r.u64()?,
        min_withdrawal: r.u64()?,
        cap_initial: r.u64()?,
        cap_step: r.u64()?,
        cap_final: r.u64()?,
        claim_window: r.u64()?,
    };
    p.check()?;
    Ok(p)
}

fn read_shard(r: &mut Reader) -> Res<u16> {
    let s = r.u16()?;
    if s > MAX_SHARD {
        return Err("shard > 39");
    }
    Ok(s)
}

fn read_genesis(r: &mut Reader) -> Res<B32> {
    let g = r.arr::<32>()?;
    if is_zero(&g) {
        return Err("genesis_hash zero");
    }
    Ok(network_id(&g))
}

fn header_words(tag: B32, mode: u8, net: &B32, atm: &[u8; 20]) -> Vec<B32> {
    vec![
        tag,
        w_u64(((PV_VERSION as u64) << 8) | mode as u64),
        w_u64(CHAIN_ID),
        *net,
        w_addr(atm),
    ]
}

fn concat(words: &[B32]) -> Vec<u8> {
    let mut v = Vec::with_capacity(words.len() * 32);
    for w in words {
        v.extend_from_slice(w);
    }
    v
}

// ---------------------------------------------------------------------------------------------
// Top level
// ---------------------------------------------------------------------------------------------

/// Withdrawal batch, ELF 0xE1. Returns the 736 B PV (§10.3).
pub fn run_batch<B: Bls>(input: &[u8]) -> Res<Vec<u8>> {
    let mut r = Reader::new(input);
    if r.u8()? != 0xE1 || r.u8()? != 0x02 {
        return Err("batch: bad magic / version");
    }
    let net = read_genesis(&mut r)?;
    let shard = read_shard(&mut r)?;
    let policy = read_policy(&mut r)?;
    let chain = read_chain::<B>(&mut r, &net, shard, 0)?;
    let h = read_attested::<B>(&mut r, &net, shard, &chain.end, &chain.end_keys)?;
    let status = read_status(&mut r, &h, shard)?;
    let batch_seq = r.u64()?;
    let atm = r.arr::<20>()?;
    if is_zero(&atm) {
        return Err("batch: atm zero");
    }
    let fee_recipient = r.arr::<20>()?;
    let leaf_count = r.u32()?;
    if leaf_count < 1 || leaf_count > MAX_LEAVES {
        return Err("batch: leaf_count out of range");
    }
    let t = status.time;
    let cap = policy.cap(t);
    let mut hashes: Vec<B32> = Vec::with_capacity(leaf_count as usize);
    let mut total: u128 = 0;
    let mut prev_id: Option<B32> = None;
    for i in 0..leaf_count {
        let p = read_state_proof(&mut r, 1, 78)?;
        let l = &p.leaf;
        if l[0] != 0x02 {
            return Err("leaf: version");
        }
        let id = b32(&l[1..33]);
        let mut recipient = [0u8; 20];
        recipient.copy_from_slice(&l[33..53]);
        let amount = le_u64(&l[53..61]);
        let max_fee = le_u64(&l[61..69]);
        let claim_not_after = le_u64(&l[69..77]);
        let sealed = l[77];
        if sealed != 1 {
            return Err("leaf: sealed != 1");
        }
        if is_zero(&id) {
            return Err("leaf: id zero");
        }
        if is_zero(&recipient) {
            return Err("leaf: recipient zero");
        }
        if amount < policy.min_withdrawal || amount as u128 > cap {
            return Err("leaf: amount outside [min, cap]");
        }
        if max_fee >= amount {
            return Err("leaf: max_fee >= amount");
        }
        if !(t < claim_not_after && claim_not_after as u128 <= t as u128 + policy.claim_window as u128) {
            return Err("leaf: claim_not_after outside (t, t + window]");
        }
        if let Some(prev) = prev_id {
            if id <= prev {
                return Err("leaf: ids not strictly ascending");
            }
        }
        prev_id = Some(id);
        if p.open(&egress_key(&id)) != h.burn_egress_root {
            return Err("leaf: does not open to burn_egress_root");
        }
        total += amount as u128;
        hashes.push(leaf_hash(shard, batch_seq, i, &id, &recipient, amount, max_fee, claim_not_after));
    }
    r.finish()?;

    let mut w = header_words(tag_batch(), MODE_BATCH, &net, &atm);
    w.extend_from_slice(&[
        w_u64(shard as u64),
        w_u64(batch_seq),
        anchor_commit(&net, shard, &chain.start),
        w_u64(chain.start.start_height),
        w_u64(chain.end.epoch),
        chain.end.committee_root,
        chain.end.pk_root,
        w_u64(chain.end.start_height),
        w_u64(chain.end.start_time),
        leaf_root(&hashes),
        w_u64(leaf_count as u64),
        w_u128(total),
        w_addr(&fee_recipient),
        w_u128(status.sealed_total),
        w_u64(status.flags as u64),
        w_u64(status.height),
        w_u64(status.time),
        policy.digest(),
    ]);
    debug_assert_eq!(w.len(), 23);
    Ok(concat(&w))
}

/// Keep-alive (mode 0x02, §10.4: 6-word head + 12 words per shard) / shard activation (mode 0x03, §10.5), ELF 0xE2.
pub fn run_keepalive<B: Bls>(input: &[u8]) -> Res<Vec<u8>> {
    let mut r = Reader::new(input);
    if r.u8()? != 0xE2 || r.u8()? != 0x02 {
        return Err("keepalive: bad magic / version");
    }
    let net = read_genesis(&mut r)?;
    let mode = r.u8()?;
    let atm = r.arr::<20>()?;
    if is_zero(&atm) {
        return Err("keepalive: atm zero");
    }
    match mode {
        MODE_KEEPALIVE => {
            let count = r.u32()?;
            if count < 1 || count > MAX_KEEPALIVE_COUNT {
                return Err("keepalive: count out of range");
            }
            let mut w = header_words(tag_keepalive(), MODE_KEEPALIVE, &net, &atm);
            w.push(w_u64(count as u64));
            let mut prev: Option<u16> = None;
            for _ in 0..count {
                let shard = read_shard(&mut r)?;
                if let Some(p) = prev {
                    if shard <= p {
                        return Err("keepalive: shards not strictly ascending");
                    }
                }
                prev = Some(shard);
                let chain = read_chain::<B>(&mut r, &net, shard, 0)?;
                let h = read_attested::<B>(&mut r, &net, shard, &chain.end, &chain.end_keys)?;
                let status = read_status(&mut r, &h, shard)?;
                w.extend_from_slice(&[
                    w_u64(shard as u64),
                    anchor_commit(&net, shard, &chain.start),
                    w_u64(chain.start.start_height),
                    w_u64(chain.end.epoch),
                    chain.end.committee_root,
                    chain.end.pk_root,
                    w_u64(chain.end.start_height),
                    w_u64(chain.end.start_time),
                    w_u128(status.sealed_total),
                    w_u64(status.flags as u64),
                    w_u64(status.time),
                    w_u64(chain.committee_unchanged as u64),
                ]);
            }
            r.finish()?;
            Ok(concat(&w))
        }
        MODE_ACTIVATE => {
            let sponsor = read_shard(&mut r)?;
            let chain = read_chain::<B>(&mut r, &net, sponsor, 0)?;
            let h = read_attested::<B>(&mut r, &net, sponsor, &chain.end, &chain.end_keys)?;
            let p = read_state_proof(&mut r, 0, 61)?;
            if !p.nodes.is_empty() {
                return Err("activate: proof path not empty");
            }
            let l = &p.leaf;
            if l[0] != 0x01 {
                return Err("activate: leaf version");
            }
            let new_shard = le_u16(&l[1..3]);
            let leaf_sponsor = le_u16(&l[3..5]);
            let epoch = le_u64(&l[5..13]);
            let root = b32(&l[13..45]);
            let start_height = le_u64(&l[45..53]);
            let start_time = le_u64(&l[53..61]);
            if new_shard > MAX_SHARD {
                return Err("activate: new_shard > 39");
            }
            if new_shard == leaf_sponsor {
                return Err("activate: new_shard == sponsor_shard");
            }
            if leaf_sponsor != sponsor {
                return Err("activate: sponsor_shard != chain shard");
            }
            if is_zero(&root) {
                return Err("activate: root zero");
            }
            if start_time == 0 {
                return Err("activate: start_time zero");
            }
            if p.open(&activate_key(new_shard)) != h.state_root {
                return Err("activate: leaf does not open to state_root");
            }
            let (new_keys, new_root) = read_new_committee::<B>(&mut r)?;
            if new_root != root {
                return Err("activate: new committee root != leaf root");
            }
            let new_pk_root = pk_root::<B>(&new_keys)?;
            r.finish()?;
            let mut w = header_words(tag_activate(), MODE_ACTIVATE, &net, &atm);
            w.extend_from_slice(&[
                w_u64(sponsor as u64),
                anchor_commit(&net, sponsor, &chain.start),
                w_u64(chain.start.start_height),
                w_u64(new_shard as u64),
                w_u64(epoch),
                root,
                new_pk_root,
                w_u64(start_height),
                w_u64(start_time),
            ]);
            debug_assert_eq!(w.len(), 14);
            Ok(concat(&w))
        }
        _ => Err("keepalive: unknown mode"),
    }
}

#[cfg(test)]
mod tests;
