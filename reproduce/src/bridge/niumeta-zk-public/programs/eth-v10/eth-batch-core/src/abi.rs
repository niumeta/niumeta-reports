//! Ethereum ABI side: keccak tags and encodings that MUST equal `NiuMetaBatchAtm.sol`.
//!
//! All words are 32-byte, right-aligned (ABI static encoding). The tag strings are compared
//! against the contract source by `tests/contract_parity.rs`.

use alloc::vec::Vec;
use tiny_keccak::{Hasher, Keccak};

// Public values v3 (P3-A §10). v2 tags / layouts are void.
pub const BATCH_PV_TAG_STR: &[u8] = b"NiuMeta_EthWithdrawBatch_v3";
pub const KEEPALIVE_PV_TAG_STR: &[u8] = b"NiuMeta_EthAnchorKeepAlive_v3";
pub const ACTIVATE_PV_TAG_STR: &[u8] = b"NiuMeta_EthShardActivate_v2";
pub const ANCHOR_COMMIT_TAG_STR: &[u8] = b"NiuMeta_EthWithdrawAnchor_v2";
pub const LEAF_TAG_STR: &[u8] = b"NiuMeta_EthWithdrawLeaf_v2";
pub const POLICY_TAG_STR: &[u8] = b"NiuMeta_EthLeafPolicy_v1";

/// Explicit PV version byte (word 1 = `PV_VERSION << 8 | mode`).
pub const PV_VERSION: u8 = 0x03;
pub const MODE_BATCH: u8 = 0x01;
pub const MODE_KEEPALIVE: u8 = 0x02;
pub const MODE_ACTIVATE: u8 = 0x03;

/// Batch PV v3 = 23 words.
pub const BATCH_PV_WORDS: usize = 23;
pub const BATCH_PV_LEN: usize = BATCH_PV_WORDS * 32;
/// Keep-alive PV v3 = 6 header words + 12 words per shard (§10.4 amendment: + status_time, committee_unchanged).
pub const KA_HEADER_WORDS: usize = 6;
pub const KA_ENTRY_WORDS: usize = 12;
/// Activation PV v2 = 14 words.
pub const ACTIVATE_PV_WORDS: usize = 14;
pub const ACTIVATE_PV_LEN: usize = ACTIVATE_PV_WORDS * 32;
/// Status flag bit 0 = NiuMeta `halt` (R2-b); all other bits must be zero.
pub const STATUS_FLAG_HALT: u8 = 0x01;

pub fn keccak256(data: &[u8]) -> [u8; 32] {
    let mut k = Keccak::v256();
    k.update(data);
    let mut out = [0u8; 32];
    k.finalize(&mut out);
    out
}

pub fn batch_pv_tag() -> [u8; 32] {
    keccak256(BATCH_PV_TAG_STR)
}
pub fn keepalive_pv_tag() -> [u8; 32] {
    keccak256(KEEPALIVE_PV_TAG_STR)
}
pub fn anchor_commit_tag() -> [u8; 32] {
    keccak256(ANCHOR_COMMIT_TAG_STR)
}
pub fn leaf_tag() -> [u8; 32] {
    keccak256(LEAF_TAG_STR)
}
pub fn activate_pv_tag() -> [u8; 32] {
    keccak256(ACTIVATE_PV_TAG_STR)
}
pub fn policy_tag() -> [u8; 32] {
    keccak256(POLICY_TAG_STR)
}
pub fn ver_mode_word(mode: u8) -> [u8; 32] {
    word_u64(((PV_VERSION as u64) << 8) | mode as u64)
}

/// `bytes32 network_id` committed in every PV and in the anchor commitment (E-4, user ruling
/// 2026-11-08): `keccak256(abi.encodePacked("NiuMeta", genesis_hash))` = keccak256 of the 7 ASCII
/// bytes `NiuMeta` followed by the 32-byte NiuMeta genesis hash. The guest reads `genesis_hash`
/// from stdin; the deployer passes the same value as `Params.networkId`.
pub fn network_id_from_genesis(genesis_hash: &[u8; 32]) -> [u8; 32] {
    let mut b = [0u8; 39];
    b[..7].copy_from_slice(b"NiuMeta");
    b[7..].copy_from_slice(genesis_hash);
    keccak256(&b)
}

/// Right-aligned unsigned word.
pub fn word_u128(v: u128) -> [u8; 32] {
    let mut w = [0u8; 32];
    w[16..].copy_from_slice(&v.to_be_bytes());
    w
}
pub fn word_u64(v: u64) -> [u8; 32] {
    word_u128(v as u128)
}
pub fn word_addr(a: &[u8; 20]) -> [u8; 32] {
    let mut w = [0u8; 32];
    w[12..].copy_from_slice(a);
    w
}

/// Committee endpoint = `NiuMetaBatchAtm.Endpoint` (v3 adds `pk_root`, P3-A §10.2).
///
/// `pk_root` is not part of the hand-off leaf; the guest fills it for the chain start and end
/// from the committee keys it holds (intermediate endpoints keep it zero).
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct Endpoint {
    pub epoch: u64,
    pub committee_root: [u8; 32],
    pub pk_root: [u8; 32],
    pub start_height: u64,
    pub start_time: u64,
}

/// `anchorCommitOf(shard, e)` (v2) =
/// `keccak256(abi.encode(ANCHOR_COMMIT_TAG_v2, networkId, uint16 shard, uint64 epoch,
///  bytes32 committeeRoot, bytes32 pkRoot, uint64 startHeight, uint64 startTime))`.
pub fn anchor_commit(network_id_word: &[u8; 32], shard: u16, e: &Endpoint) -> [u8; 32] {
    let mut b = Vec::with_capacity(8 * 32);
    b.extend_from_slice(&anchor_commit_tag());
    b.extend_from_slice(network_id_word);
    b.extend_from_slice(&word_u64(shard as u64));
    b.extend_from_slice(&word_u64(e.epoch));
    b.extend_from_slice(&e.committee_root);
    b.extend_from_slice(&e.pk_root);
    b.extend_from_slice(&word_u64(e.start_height));
    b.extend_from_slice(&word_u64(e.start_time));
    keccak256(&b)
}

/// EIP-2537 G1 encoding (128 B) from an uncompressed zkcrypto/IETF G1 point (96 B, x ‖ y big
/// endian, flag bits in the top 3 bits of byte 0 which MUST be zero for a finite uncompressed point).
pub fn eip2537_g1_from_uncompressed(u: &[u8; 96]) -> [u8; 128] {
    assert_eq!(u[0] & 0xE0, 0, "G1 uncompressed: flag bits set (infinity / compressed not allowed)");
    let mut o = [0u8; 128];
    o[16..64].copy_from_slice(&u[..48]);
    o[80..128].copy_from_slice(&u[48..]);
    o
}

/// Committee pk keccak Merkle root (P3-A §10.2): leaf i = keccak256(EIP-2537 key i), canonical
/// order, width 256, zero padding, node = keccak(l ‖ r). Requires exactly 129 keys.
pub fn pk_root(eip_keys: &[[u8; 128]]) -> [u8; 32] {
    assert_eq!(eip_keys.len(), 129, "pk_root: committee must have 129 keys");
    let leaves: Vec<[u8; 32]> = eip_keys.iter().map(|k| keccak256(k)).collect();
    keccak_merkle_root(&leaves)
}

/// Merkle path (8 siblings, bottom-up) of member `i` under [`pk_root`] (tests / pause tooling).
pub fn pk_path(eip_keys: &[[u8; 128]], i: usize) -> Vec<[u8; 32]> {
    let leaves: Vec<[u8; 32]> = eip_keys.iter().map(|k| keccak256(k)).collect();
    keccak_merkle_path(&leaves, i)
}

/// C-8 / G-7 / G-1 leaf policy (P3-A §10.8). Values are prover inputs bound by `policy_digest`.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct LeafPolicy {
    pub deployed_at: u64,
    pub min_withdrawal: u64,
    pub hourly_cap_initial: u64,
    pub hourly_cap_step: u64,
    pub hourly_cap_final: u64,
    pub claim_window: u64,
}

impl LeafPolicy {
    /// Shape rules (panics): initial ≤ final, min ≥ 1, window ≥ 1.
    pub fn check(&self) {
        assert!(self.hourly_cap_initial <= self.hourly_cap_final, "policy: hourly initial > final");
        assert!(self.min_withdrawal >= 1, "policy: min_withdrawal zero");
        assert!(self.claim_window >= 1, "policy: claim_window zero");
    }

    /// `keccak256(abi.encode(POLICY_TAG, uint64 deployedAt, uint256 minWithdrawal,
    ///  uint256 hourlyCapInitial, uint256 hourlyCapStep, uint256 hourlyCapFinal, uint64 claimWindow))`.
    pub fn digest(&self) -> [u8; 32] {
        let mut b = Vec::with_capacity(7 * 32);
        b.extend_from_slice(&policy_tag());
        b.extend_from_slice(&word_u64(self.deployed_at));
        b.extend_from_slice(&word_u64(self.min_withdrawal));
        b.extend_from_slice(&word_u64(self.hourly_cap_initial));
        b.extend_from_slice(&word_u64(self.hourly_cap_step));
        b.extend_from_slice(&word_u64(self.hourly_cap_final));
        b.extend_from_slice(&word_u64(self.claim_window));
        keccak256(&b)
    }

    /// Per-leaf upper bound `hourlyCapOf(d − 1)`, d = whole days since `deployed_at` at `now`
    /// (0 if `now < deployed_at`), `d − 1` saturating at 0 (C-8 note).
    pub fn leaf_cap(&self, now: u64) -> u128 {
        let d = if now >= self.deployed_at { (now - self.deployed_at) / 86_400 } else { 0 };
        let dm1 = d.saturating_sub(1) as u128;
        let c = self.hourly_cap_initial as u128 + self.hourly_cap_step as u128 * dm1;
        let f = self.hourly_cap_final as u128;
        if c > f { f } else { c }
    }
}

/// Contract `Leaf` (claim-side view of one batch leaf).
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct ContractLeaf {
    pub index: u32,
    pub withdrawal_id: [u8; 32],
    pub recipient: [u8; 20],
    pub amount: u128,
    pub max_fee: u128,
    pub claim_not_after: u64,
}

/// `leafHashOf(shard, batchSeq, l)` (v2) =
/// `keccak256(abi.encode(LEAF_TAG_v2, uint16 shard, uint64 batchSeq, uint32 index,
///  bytes32 withdrawalId, address recipient, uint128 amount, uint128 maxFee, uint64 claimNotAfter))`.
pub fn leaf_hash(shard: u16, batch_seq: u64, l: &ContractLeaf) -> [u8; 32] {
    let mut b = Vec::with_capacity(9 * 32);
    b.extend_from_slice(&leaf_tag());
    b.extend_from_slice(&word_u64(shard as u64));
    b.extend_from_slice(&word_u64(batch_seq));
    b.extend_from_slice(&word_u64(l.index as u64));
    b.extend_from_slice(&l.withdrawal_id);
    b.extend_from_slice(&word_addr(&l.recipient));
    b.extend_from_slice(&word_u128(l.amount));
    b.extend_from_slice(&word_u128(l.max_fee));
    b.extend_from_slice(&word_u64(l.claim_not_after));
    keccak256(&b)
}

pub fn hash_pair(a: &[u8; 32], b: &[u8; 32]) -> [u8; 32] {
    let mut buf = [0u8; 64];
    buf[..32].copy_from_slice(a);
    buf[32..].copy_from_slice(b);
    keccak256(&buf)
}

/// Contract `_depth(n)`: smallest d with 2^d ≥ n.
pub fn merkle_depth(n: usize) -> usize {
    let mut x = 1usize;
    let mut d = 0usize;
    while x < n {
        x <<= 1;
        d += 1;
    }
    d
}

/// Keccak Merkle root as `_checkLeaf` verifies it: width 2^depth, padding leaves = 0,
/// node = keccak(left ‖ right); n == 1 ⇒ root = leaf. Panics on n == 0.
pub fn keccak_merkle_root(leaves: &[[u8; 32]]) -> [u8; 32] {
    assert!(!leaves.is_empty(), "keccak_merkle_root: empty leaf set");
    let mut level: Vec<[u8; 32]> = leaves.to_vec();
    let width = 1usize << merkle_depth(leaves.len());
    level.resize(width, [0u8; 32]);
    while level.len() > 1 {
        let mut next = Vec::with_capacity(level.len() / 2);
        for pair in level.chunks(2) {
            next.push(hash_pair(&pair[0], &pair[1]));
        }
        level = next;
    }
    level[0]
}

/// Merkle path of leaf `index` (siblings bottom-up), as `claim(..., path)` expects.
pub fn keccak_merkle_path(leaves: &[[u8; 32]], index: usize) -> Vec<[u8; 32]> {
    let mut level: Vec<[u8; 32]> = leaves.to_vec();
    level.resize(1usize << merkle_depth(leaves.len()), [0u8; 32]);
    let mut idx = index;
    let mut path = Vec::new();
    while level.len() > 1 {
        path.push(level[idx ^ 1]);
        level = level.chunks(2).map(|p| hash_pair(&p[0], &p[1])).collect();
        idx >>= 1;
    }
    path
}

/// Contract-side root recomputation from a leaf and path (for tests).
pub fn keccak_root_from_path(leaf: &[u8; 32], index: u32, path: &[[u8; 32]]) -> [u8; 32] {
    let mut h = *leaf;
    for (i, sib) in path.iter().enumerate() {
        h = if (index >> i) & 1 == 0 { hash_pair(&h, sib) } else { hash_pair(sib, &h) };
    }
    h
}

/// NiuMeta egress status carried by every batch / keep-alive entry (P3-A §10.7).
#[derive(Clone, Copy, Debug, PartialEq, Eq, Default)]
pub struct StatusOut {
    pub sealed_total: u128,
    pub flags: u8,
    pub height: u64,
    pub time: u64,
}

/// Batch public values v3 (23 words, P3-A §10.3).
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct BatchPv {
    pub chain_id: u64,
    pub network_id_word: [u8; 32],
    pub atm: [u8; 20],
    pub shard: u16,
    pub batch_seq: u64,
    pub prev_anchor: [u8; 32],
    pub prev_start_height: u64,
    pub end: Endpoint,
    pub leaf_root: [u8; 32],
    pub leaf_count: u32,
    pub total_amount: u128,
    pub fee_recipient: [u8; 20],
    pub status: StatusOut,
    pub policy_digest: [u8; 32],
}

fn common_header(b: &mut Vec<u8>, tag: [u8; 32], mode: u8, chain_id: u64, net: &[u8; 32], atm: &[u8; 20]) {
    b.extend_from_slice(&tag);
    b.extend_from_slice(&ver_mode_word(mode));
    b.extend_from_slice(&word_u64(chain_id));
    b.extend_from_slice(net);
    b.extend_from_slice(&word_addr(atm));
}

fn endpoint_words(b: &mut Vec<u8>, e: &Endpoint) {
    b.extend_from_slice(&word_u64(e.epoch));
    b.extend_from_slice(&e.committee_root);
    b.extend_from_slice(&e.pk_root);
    b.extend_from_slice(&word_u64(e.start_height));
    b.extend_from_slice(&word_u64(e.start_time));
}

pub fn encode_batch_pv(p: &BatchPv) -> Vec<u8> {
    let mut b = Vec::with_capacity(BATCH_PV_LEN);
    common_header(&mut b, batch_pv_tag(), MODE_BATCH, p.chain_id, &p.network_id_word, &p.atm); // 0-4
    b.extend_from_slice(&word_u64(p.shard as u64)); // 5
    b.extend_from_slice(&word_u64(p.batch_seq)); // 6
    b.extend_from_slice(&p.prev_anchor); // 7
    b.extend_from_slice(&word_u64(p.prev_start_height)); // 8
    endpoint_words(&mut b, &p.end); // 9-13
    b.extend_from_slice(&p.leaf_root); // 14
    b.extend_from_slice(&word_u64(p.leaf_count as u64)); // 15
    b.extend_from_slice(&word_u128(p.total_amount)); // 16
    b.extend_from_slice(&word_addr(&p.fee_recipient)); // 17
    b.extend_from_slice(&word_u128(p.status.sealed_total)); // 18
    b.extend_from_slice(&word_u64(p.status.flags as u64)); // 19
    b.extend_from_slice(&word_u64(p.status.height)); // 20
    b.extend_from_slice(&word_u64(p.status.time)); // 21
    b.extend_from_slice(&p.policy_digest); // 22
    assert_eq!(b.len(), BATCH_PV_LEN);
    b
}

/// One keep-alive entry v3 (12 words).
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct KeepAliveEntry {
    pub shard: u16,
    pub prev_anchor: [u8; 32],
    pub prev_start_height: u64,
    pub end: Endpoint,
    pub status: StatusOut,
    /// Every hop of the chain kept the committee root (0 hops ⇒ true); frozen-shard rule input.
    pub committee_unchanged: bool,
}

/// Keep-alive PV v3; entries MUST be strictly ascending by shard (asserted).
pub fn encode_keepalive_pv(
    chain_id: u64,
    network_id_word: &[u8; 32],
    atm: &[u8; 20],
    entries: &[KeepAliveEntry],
) -> Vec<u8> {
    assert!(!entries.is_empty(), "keepalive: no entries");
    for w in entries.windows(2) {
        assert!(w[0].shard < w[1].shard, "keepalive: shards must be strictly ascending");
    }
    let mut b = Vec::with_capacity((KA_HEADER_WORDS + KA_ENTRY_WORDS * entries.len()) * 32);
    common_header(&mut b, keepalive_pv_tag(), MODE_KEEPALIVE, chain_id, network_id_word, atm);
    b.extend_from_slice(&word_u64(entries.len() as u64));
    for e in entries {
        b.extend_from_slice(&word_u64(e.shard as u64));
        b.extend_from_slice(&e.prev_anchor);
        b.extend_from_slice(&word_u64(e.prev_start_height));
        endpoint_words(&mut b, &e.end);
        b.extend_from_slice(&word_u128(e.status.sealed_total));
        b.extend_from_slice(&word_u64(e.status.flags as u64));
        b.extend_from_slice(&word_u64(e.status.time));
        b.extend_from_slice(&word_u64(e.committee_unchanged as u64));
    }
    b
}

/// Shard-activation PV v2 (14 words, P3-A §10.5).
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct ActivatePv {
    pub chain_id: u64,
    pub network_id_word: [u8; 32],
    pub atm: [u8; 20],
    pub sponsor_shard: u16,
    pub sponsor_prev_anchor: [u8; 32],
    pub sponsor_prev_start_height: u64,
    pub shard: u16,
    pub end: Endpoint,
}

pub fn encode_activate_pv(p: &ActivatePv) -> Vec<u8> {
    let mut b = Vec::with_capacity(ACTIVATE_PV_LEN);
    common_header(&mut b, activate_pv_tag(), MODE_ACTIVATE, p.chain_id, &p.network_id_word, &p.atm);
    b.extend_from_slice(&word_u64(p.sponsor_shard as u64));
    b.extend_from_slice(&p.sponsor_prev_anchor);
    b.extend_from_slice(&word_u64(p.sponsor_prev_start_height));
    b.extend_from_slice(&word_u64(p.shard as u64));
    endpoint_words(&mut b, &p.end);
    assert_eq!(b.len(), ACTIVATE_PV_LEN);
    b
}
