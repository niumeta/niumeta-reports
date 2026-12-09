//! Minimal SSZ merkleization (consensus-specs `ssz/simple-serialize.md`, `ssz/merkle-proofs.md`), written for this
//! guest only. Covers exactly the E-tier (Electra / Fulu) types the statement touches.

use crate::sha::h64;
use crate::{Reject, R};
use alloc::vec::Vec;

/// Zero-subtree hashes `Z[d]` = root of a depth-`d` all-zero tree.
pub struct Zh(pub [[u8; 32]; 64]);

impl Zh {
    /// Compute all 64 levels.
    pub fn new() -> Self {
        let mut z = [[0u8; 32]; 64];
        for d in 1..64 {
            z[d] = h64(&z[d - 1], &z[d - 1]);
        }
        Zh(z)
    }
}

impl Default for Zh {
    fn default() -> Self {
        Self::new()
    }
}

/// uint64 as a 32-byte chunk (little-endian, zero padded).
#[inline]
pub fn chunk_u64(v: u64) -> [u8; 32] {
    let mut c = [0u8; 32];
    c[..8].copy_from_slice(&v.to_le_bytes());
    c
}

/// `mix_in_length(root, len)`
#[inline]
pub fn mix_len(root: &[u8; 32], len: u64) -> [u8; 32] {
    h64(root, &chunk_u64(len))
}

/// Merkle root of up to `2^depth` chunks, padding with zero chunks (small fixed containers / vectors).
pub fn merkle_small(chunks: &[[u8; 32]], depth: u32, zh: &Zh) -> [u8; 32] {
    let mut m = Merk::new(depth);
    for c in chunks {
        m.push(c);
    }
    m.finish(zh)
}

/// Streaming merkleizer for a list / vector with chunk limit `2^depth`.
pub struct Merk {
    lv: Vec<[u8; 32]>,
    count: u64,
    depth: u32,
}

impl Merk {
    /// New merkleizer for a tree of `depth` levels (≤ 63).
    pub fn new(depth: u32) -> Self {
        Self { lv: alloc::vec![[0u8; 32]; depth as usize + 1], count: 0, depth }
    }
    /// Number of leaves pushed.
    pub fn count(&self) -> u64 {
        self.count
    }
    /// Push one leaf. Caller guarantees `count < 2^depth` (checked by [`Merk::try_push`]).
    #[inline]
    pub fn push(&mut self, leaf: &[u8; 32]) {
        let mut n = self.count;
        let mut node = *leaf;
        let mut l = 0usize;
        while n & 1 == 1 {
            node = h64(&self.lv[l], &node);
            n >>= 1;
            l += 1;
        }
        self.lv[l] = node;
        self.count += 1;
    }
    /// Push with capacity check.
    pub fn try_push(&mut self, leaf: &[u8; 32]) -> R<()> {
        if self.count >= (1u64 << self.depth) {
            return Err(Reject::Input);
        }
        self.push(leaf);
        Ok(())
    }
    /// Root of the (zero-padded) tree.
    pub fn finish(&self, zh: &Zh) -> [u8; 32] {
        let d = self.depth as usize;
        if self.count == 1u64 << d {
            return self.lv[d];
        }
        let mut cur: Option<[u8; 32]> = None;
        for l in 0..d {
            if (self.count >> l) & 1 == 1 {
                let right = cur.unwrap_or(zh.0[l]);
                cur = Some(h64(&self.lv[l], &right));
            } else if let Some(c) = cur {
                cur = Some(h64(&c, &zh.0[l]));
            }
        }
        cur.unwrap_or(zh.0[d])
    }
}

/// `BeaconBlockHeader` (5 fields).
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct Header {
    /// slot
    pub slot: u64,
    /// proposer_index
    pub proposer_index: u64,
    /// parent_root
    pub parent_root: [u8; 32],
    /// state_root
    pub state_root: [u8; 32],
    /// body_root
    pub body_root: [u8; 32],
}

impl Header {
    /// `hash_tree_root`
    pub fn root(&self, zh: &Zh) -> [u8; 32] {
        merkle_small(
            &[chunk_u64(self.slot), chunk_u64(self.proposer_index), self.parent_root, self.state_root, self.body_root],
            3,
            zh,
        )
    }
}

/// `Checkpoint` hash_tree_root.
#[inline]
pub fn checkpoint_root(epoch: u64, root: &[u8; 32]) -> [u8; 32] {
    h64(&chunk_u64(epoch), root)
}

/// `AttestationData` (E tier).
#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash)]
pub struct AttData {
    /// slot
    pub slot: u64,
    /// committee index (Electra: must be 0)
    pub index: u64,
    /// beacon_block_root
    pub beacon_block_root: [u8; 32],
    /// source checkpoint (epoch, root)
    pub source: (u64, [u8; 32]),
    /// target checkpoint (epoch, root)
    pub target: (u64, [u8; 32]),
}

impl AttData {
    /// `hash_tree_root`
    pub fn root(&self, zh: &Zh) -> [u8; 32] {
        merkle_small(
            &[
                chunk_u64(self.slot),
                chunk_u64(self.index),
                self.beacon_block_root,
                checkpoint_root(self.source.0, &self.source.1),
                checkpoint_root(self.target.0, &self.target.1),
            ],
            3,
            zh,
        )
    }
}

/// hash_tree_root of a 96-byte BLS signature (`Bytes96`, 3 chunks → depth 2).
pub fn sig_root(sig: &[u8; 96], zh: &Zh) -> [u8; 32] {
    let mut c = [[0u8; 32]; 3];
    for i in 0..3 {
        c[i].copy_from_slice(&sig[32 * i..32 * i + 32]);
    }
    merkle_small(&c, 2, zh)
}

/// hash_tree_root of a 48-byte BLS pubkey (`Bytes48`, 2 chunks → depth 1).
#[inline]
pub fn pubkey_root(pk: &[u8]) -> [u8; 32] {
    let mut a = [0u8; 32];
    let mut b = [0u8; 32];
    a.copy_from_slice(&pk[..32]);
    b[..16].copy_from_slice(&pk[32..48]);
    h64(&a, &b)
}

/// Length of an SSZ-serialized `Validator`.
pub const VALIDATOR_SSZ_LEN: usize = 121;

/// Parsed SSZ `Validator` (phase0 layout, unchanged through Fulu).
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct Validator {
    /// pubkey (compressed G1)
    pub pubkey: [u8; 48],
    /// withdrawal_credentials
    pub withdrawal_credentials: [u8; 32],
    /// effective_balance (gwei)
    pub effective_balance: u64,
    /// slashed (SSZ boolean: 0 / 1)
    pub slashed: bool,
    /// activation_eligibility_epoch
    pub activation_eligibility_epoch: u64,
    /// activation_epoch
    pub activation_epoch: u64,
    /// exit_epoch
    pub exit_epoch: u64,
    /// withdrawable_epoch
    pub withdrawable_epoch: u64,
}

fn le64(b: &[u8]) -> u64 {
    let mut a = [0u8; 8];
    a.copy_from_slice(&b[..8]);
    u64::from_le_bytes(a)
}

impl Validator {
    /// Strict SSZ decode (boolean byte must be 0 or 1).
    pub fn decode(b: &[u8; VALIDATOR_SSZ_LEN]) -> R<Self> {
        let mut pubkey = [0u8; 48];
        pubkey.copy_from_slice(&b[0..48]);
        let mut wc = [0u8; 32];
        wc.copy_from_slice(&b[48..80]);
        let slashed = match b[88] {
            0 => false,
            1 => true,
            _ => return Err(Reject::Input),
        };
        Ok(Self {
            pubkey,
            withdrawal_credentials: wc,
            effective_balance: le64(&b[80..88]),
            slashed,
            activation_eligibility_epoch: le64(&b[89..97]),
            activation_epoch: le64(&b[97..105]),
            exit_epoch: le64(&b[105..113]),
            withdrawable_epoch: le64(&b[113..121]),
        })
    }
    /// `hash_tree_root`
    pub fn root(&self, zh: &Zh) -> [u8; 32] {
        let mut sl = [0u8; 32];
        sl[0] = self.slashed as u8;
        merkle_small(
            &[
                pubkey_root(&self.pubkey),
                self.withdrawal_credentials,
                chunk_u64(self.effective_balance),
                sl,
                chunk_u64(self.activation_eligibility_epoch),
                chunk_u64(self.activation_epoch),
                chunk_u64(self.exit_epoch),
                chunk_u64(self.withdrawable_epoch),
            ],
            3,
            zh,
        )
    }
}

/// Domain type `DOMAIN_BEACON_ATTESTER`.
pub const DOMAIN_BEACON_ATTESTER: [u8; 4] = [1, 0, 0, 0];

/// `compute_domain(DOMAIN_BEACON_ATTESTER, fork_version, genesis_validators_root)`
pub fn attester_domain(fork_version: &[u8; 4], gvr: &[u8; 32]) -> [u8; 32] {
    let mut v = [0u8; 32];
    v[..4].copy_from_slice(fork_version);
    let fdr = h64(&v, gvr);
    let mut d = [0u8; 32];
    d[..4].copy_from_slice(&DOMAIN_BEACON_ATTESTER);
    d[4..].copy_from_slice(&fdr[..28]);
    d
}

/// `compute_signing_root(object_root, domain)` = hash_tree_root(SigningData)
#[inline]
pub fn signing_root(object_root: &[u8; 32], domain: &[u8; 32]) -> [u8; 32] {
    h64(object_root, domain)
}

/// Floor log2 of a gindex (its depth).
#[inline]
pub fn depth_of(g: u64) -> u32 {
    63 - g.leading_zeros()
}

/// `calculate_multi_merkle_root` (consensus-specs `ssz/merkle-proofs.md`).
///
/// `leaves` must be sorted by gindex **descending**, gindices ≥ 1, pairwise distinct and none an ancestor of
/// another (the caller builds this list from fixed gindices). `helpers` are in `get_helper_indices` order (gindex
/// descending) and must be consumed exactly. Returns the root (gindex 1).
pub fn multiproof_root(leaves: &[(u64, [u8; 32])], helpers: &[[u8; 32]]) -> R<[u8; 32]> {
    if leaves.is_empty() {
        return Err(Reject::Proof);
    }
    for w in leaves.windows(2) {
        if w[0].0 <= w[1].0 {
            return Err(Reject::Proof);
        }
    }
    let mut cur: Vec<(u64, [u8; 32])> = leaves.to_vec();
    let mut hp = 0usize;
    loop {
        if cur.len() == 1 && cur[0].0 == 1 {
            break;
        }
        if cur[0].0 <= 1 {
            return Err(Reject::Proof);
        }
        let d = depth_of(cur[0].0);
        // nodes at depth d form a prefix (descending gindex)
        let mut end = 0;
        while end < cur.len() && depth_of(cur[end].0) == d {
            end += 1;
        }
        let mut parents: Vec<(u64, [u8; 32])> = Vec::with_capacity(end / 2 + 1);
        let mut i = 0;
        while i < end {
            let (k, h) = cur[i];
            if k & 1 == 1 && i + 1 < end && cur[i + 1].0 == k - 1 {
                parents.push((k >> 1, h64(&cur[i + 1].1, &h)));
                i += 2;
            } else {
                let sib = *helpers.get(hp).ok_or(Reject::Proof)?;
                hp += 1;
                let p = if k & 1 == 1 { h64(&sib, &h) } else { h64(&h, &sib) };
                parents.push((k >> 1, p));
                i += 1;
            }
        }
        // merge parents (all at depth d-1, descending) with the remaining shallower nodes
        let rest = &cur[end..];
        let mut next = Vec::with_capacity(parents.len() + rest.len());
        let (mut a, mut b) = (0, 0);
        while a < parents.len() || b < rest.len() {
            if b == rest.len() || (a < parents.len() && parents[a].0 > rest[b].0) {
                next.push(parents[a]);
                a += 1;
            } else if a == parents.len() || rest[b].0 > parents[a].0 {
                next.push(rest[b]);
                b += 1;
            } else {
                // a computed node collides with a supplied leaf: leaf set not independent
                return Err(Reject::Proof);
            }
        }
        cur = next;
    }
    if hp != helpers.len() {
        return Err(Reject::Proof);
    }
    Ok(cur[0].1)
}

/// gindex of child path: `g · 2^depth + idx`.
#[inline]
pub fn sub_gindex(g: u64, depth: u32, idx: u64) -> u64 {
    (g << depth) | idx
}

/// Electra / Fulu `BeaconState` field gindices (depth 6), P3-B §2.7 E tier.
pub mod state_g {
    /// genesis_validators_root
    pub const GVR: u64 = 65;
    /// slot
    pub const SLOT: u64 = 66;
    /// fork
    pub const FORK: u64 = 67;
    /// block_roots (Vector[Root, 8192] → subtree depth 13)
    pub const BLOCK_ROOTS: u64 = 69;
    /// validators (List; data root at 150, length at 151)
    pub const VALIDATORS: u64 = 75;
    /// deposit_balance_to_consume
    pub const DEPOSIT_BTC: u64 = 93;
    /// exit_balance_to_consume
    pub const EXIT_BTC: u64 = 94;
    /// consolidation_balance_to_consume
    pub const CONSOLIDATION_BTC: u64 = 96;
    /// SLOTS_PER_HISTORICAL_ROOT
    pub const SLOTS_PER_HISTORICAL_ROOT: u64 = 8192;
}

/// Electra / Fulu `BeaconBlockBody` execution payload field gindices (P3-B §2.6 E tier).
pub mod body_g {
    /// execution_payload.state_root
    pub const EXEC_STATE_ROOT: u64 = 802;
    /// execution_payload.block_number
    pub const EXEC_BLOCK_NUMBER: u64 = 806;
    /// execution_payload.block_hash
    pub const EXEC_BLOCK_HASH: u64 = 812;
}

/// `Fork` container root.
pub fn fork_root(prev: &[u8; 4], cur: &[u8; 4], epoch: u64) -> [u8; 32] {
    let mut a = [0u8; 32];
    a[..4].copy_from_slice(prev);
    let mut b = [0u8; 32];
    b[..4].copy_from_slice(cur);
    let l = h64(&a, &b);
    let r = h64(&chunk_u64(epoch), &[0u8; 32]);
    h64(&l, &r)
}

/// Streaming hash_tree_root of `attesting_indices` (List[uint64, 131072], packed 4 per chunk, length mixed in).
pub struct IndicesRoot {
    merk: Merk,
    chunk: [u8; 32],
    in_chunk: usize,
    len: u64,
}

impl IndicesRoot {
    /// New.
    pub fn new() -> Self {
        Self { merk: Merk::new(ATTESTING_INDICES_DEPTH), chunk: [0u8; 32], in_chunk: 0, len: 0 }
    }
    /// Append one index (little-endian bytes as they appear in SSZ).
    #[inline]
    pub fn push_le(&mut self, le: &[u8]) -> R<()> {
        self.chunk[self.in_chunk * 8..self.in_chunk * 8 + 8].copy_from_slice(&le[..8]);
        self.in_chunk += 1;
        self.len += 1;
        if self.in_chunk == 4 {
            self.merk.try_push(&self.chunk)?;
            self.chunk = [0u8; 32];
            self.in_chunk = 0;
        }
        Ok(())
    }
    /// Append a run of indices given as their packed little-endian SSZ bytes (`le.len() % 8 == 0`); whole 32-byte
    /// chunks go to the merkleizer without an intermediate copy when the run starts on a chunk boundary.
    pub fn push_packed(&mut self, mut le: &[u8]) -> R<()> {
        debug_assert!(le.len() % 8 == 0);
        while self.in_chunk != 0 && !le.is_empty() {
            self.push_le(&le[..8])?;
            le = &le[8..];
        }
        let full = le.len() / 32 * 32;
        for c in le[..full].chunks_exact(32) {
            let mut a = [0u8; 32];
            a.copy_from_slice(c);
            self.merk.try_push(&a)?;
        }
        self.len += (full / 8) as u64;
        for e in le[full..].chunks_exact(8) {
            self.push_le(e)?;
        }
        Ok(())
    }
    /// Root with length mixed in.
    pub fn finish(mut self, zh: &Zh) -> R<[u8; 32]> {
        if self.in_chunk > 0 {
            self.merk.try_push(&self.chunk)?;
        }
        Ok(mix_len(&self.merk.finish(zh), self.len))
    }
}

impl Default for IndicesRoot {
    fn default() -> Self {
        Self::new()
    }
}

/// `hash_tree_root(IndexedAttestation)` from its three field roots.
pub fn indexed_attestation_root(indices_root: &[u8; 32], data: &AttData, sig: &[u8; 96], zh: &Zh) -> [u8; 32] {
    merkle_small(&[*indices_root, data.root(zh), sig_root(sig, zh), [0u8; 32]], 2, zh)
}

/// Limit of `IndexedAttestation.attesting_indices` (E tier: MAX_VALIDATORS_PER_COMMITTEE · MAX_COMMITTEES_PER_SLOT).
pub const MAX_ATTESTING_INDICES: usize = 2048 * 64;
/// Chunk depth of that list (131072 / 4 = 2^15 chunks).
pub const ATTESTING_INDICES_DEPTH: u32 = 15;
/// SLOTS_PER_EPOCH
pub const SLOTS_PER_EPOCH: u64 = 32;
/// FAR_FUTURE_EPOCH
pub const FAR_FUTURE_EPOCH: u64 = u64::MAX;
/// Validators list chunk depth (VALIDATOR_REGISTRY_LIMIT = 2^40)
pub const VALIDATORS_DEPTH: u32 = 40;
