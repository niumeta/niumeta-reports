//! Minimal SSZ merkleization written to the consensus-specs `ssz/simple-serialize.md` (P3-B §4.2: "按 spec 自写最小实现").
//! Only the shapes the E tier (Electra / Fulu) needs.

use crate::err::{Error, R};
use crate::sha::hash2;
use alloc::vec::Vec;

pub type H = [u8; 32];
pub const Z: H = [0u8; 32];

/// zero_hashes[d] = root of a depth-d tree of zero chunks.
pub struct Zh(pub [H; 65]);

impl Zh {
    pub fn new() -> Self {
        let mut z = [Z; 65];
        for d in 1..65 {
            z[d] = hash2(&z[d - 1], &z[d - 1]);
        }
        Zh(z)
    }
}

impl Default for Zh {
    fn default() -> Self {
        Self::new()
    }
}

#[inline]
pub fn chunk_u64(v: u64) -> H {
    let mut c = Z;
    c[..8].copy_from_slice(&v.to_le_bytes());
    c
}

#[inline]
pub fn chunk_bytes(b: &[u8]) -> H {
    let mut c = Z;
    c[..b.len()].copy_from_slice(b);
    c
}

#[inline]
pub fn mix_len(root: &H, len: u64) -> H {
    hash2(root, &chunk_u64(len))
}

/// Root of 2^k leaves (in place; `v.len()` must be a power of two ≥ 1).
pub fn merkle_pow2(v: &mut [H]) -> H {
    let mut n = v.len();
    debug_assert!(n.is_power_of_two());
    while n > 1 {
        for i in 0..n / 2 {
            v[i] = hash2(&v[2 * i], &v[2 * i + 1]);
        }
        n /= 2;
    }
    v[0]
}

/// `merkleize(pack(bytes), limit = 2^depth chunks)`: chunks are the 32-byte slices of `data`, last one zero-padded.
pub fn merkleize_bytes(data: &[u8], depth: u32, zh: &Zh) -> R<H> {
    let c = data.len().div_ceil(32);
    if c == 0 {
        return Ok(zh.0[depth as usize]);
    }
    if depth < 64 && (c as u64) > (1u64 << depth) {
        return Err(Error::Ssz);
    }
    let get = |i: usize| -> H {
        let s = 32 * i;
        if s + 32 <= data.len() {
            let mut h = Z;
            h.copy_from_slice(&data[s..s + 32]);
            h
        } else {
            chunk_bytes(&data[s..])
        }
    };
    if depth == 0 {
        return Ok(get(0));
    }
    let mut layer: Vec<H> = Vec::with_capacity(c.div_ceil(2));
    for i in 0..c.div_ceil(2) {
        let l = get(2 * i);
        let r = if 2 * i + 1 < c { get(2 * i + 1) } else { Z };
        layer.push(hash2(&l, &r));
    }
    for d in 1..depth as usize {
        let m = layer.len().div_ceil(2);
        for i in 0..m {
            let l = layer[2 * i];
            let r = if 2 * i + 1 < layer.len() { layer[2 * i + 1] } else { zh.0[d] };
            layer[i] = hash2(&l, &r);
        }
        layer.truncate(m);
    }
    Ok(layer[0])
}

/// Root from a leaf and its Merkle branch: `index` is the leaf position inside a depth-`branch.len()` subtree
/// (branch[0] is the deepest sibling), as consensus-specs `is_valid_merkle_branch`.
pub fn branch_root(leaf: &H, index: u64, branch: &[H]) -> H {
    let mut v = *leaf;
    for (i, s) in branch.iter().enumerate() {
        v = if (index >> i) & 1 == 1 { hash2(s, &v) } else { hash2(&v, s) };
    }
    v
}

/// Incremental merkleizer for a list of up to 2^depth leaves (O(log n) memory).
pub struct Stream {
    lvl: [H; 64],
    count: u64,
}

impl Stream {
    pub fn new() -> Self {
        Stream { lvl: [Z; 64], count: 0 }
    }

    pub fn push(&mut self, leaf: H) {
        let mut h = leaf;
        let mut c = self.count;
        let mut k = 0;
        while c & 1 == 1 {
            h = hash2(&self.lvl[k], &h);
            c >>= 1;
            k += 1;
        }
        self.lvl[k] = h;
        self.count += 1;
    }

    pub fn count(&self) -> u64 {
        self.count
    }

    pub fn finish(&self, depth: u32, zh: &Zh) -> R<H> {
        let depth = depth as usize;
        if self.count == 0 {
            return Ok(zh.0[depth]);
        }
        if depth < 64 && self.count > (1u64 << depth) {
            return Err(Error::Ssz);
        }
        if depth < 64 && self.count == (1u64 << depth) {
            return Ok(self.lvl[depth]);
        }
        let mut acc: Option<H> = None;
        for k in 0..depth {
            let bit = (self.count >> k) & 1 == 1;
            acc = match (bit, acc) {
                (true, Some(x)) => Some(hash2(&self.lvl[k], &x)),
                (true, None) => Some(hash2(&self.lvl[k], &zh.0[k])),
                (false, Some(x)) => Some(hash2(&x, &zh.0[k])),
                (false, None) => None,
            };
        }
        acc.ok_or(Error::Ssz)
    }
}

impl Default for Stream {
    fn default() -> Self {
        Self::new()
    }
}

// ───────────────────────── container roots ─────────────────────────

/// `BeaconBlockHeader` (5 fields, padded to 8).
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct Header {
    pub slot: u64,
    pub proposer_index: u64,
    pub parent_root: H,
    pub state_root: H,
    pub body_root: H,
}

pub fn htr_header(h: &Header, zh: &Zh) -> H {
    let a = hash2(&chunk_u64(h.slot), &chunk_u64(h.proposer_index));
    let b = hash2(&h.parent_root, &h.state_root);
    let c = hash2(&h.body_root, &Z);
    hash2(&hash2(&a, &b), &hash2(&c, &zh.0[1]))
}

/// `Checkpoint {epoch, root}`.
pub fn htr_checkpoint(epoch: u64, root: &H) -> H {
    hash2(&chunk_u64(epoch), root)
}

/// `Fork {previous_version, current_version, epoch}`.
pub fn htr_fork(prev: &[u8; 4], cur: &[u8; 4], epoch: u64) -> H {
    hash2(&hash2(&chunk_bytes(prev), &chunk_bytes(cur)), &hash2(&chunk_u64(epoch), &Z))
}

/// SSZ `Validator` (121 bytes: pubkey 48 ‖ withdrawal_credentials 32 ‖ effective_balance 8 ‖ slashed 1 ‖
/// activation_eligibility_epoch 8 ‖ activation_epoch 8 ‖ exit_epoch 8 ‖ withdrawable_epoch 8).
pub const VALIDATOR_LEN: usize = 121;

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct Validator<'a> {
    pub raw: &'a [u8; VALIDATOR_LEN],
}

#[inline]
fn le64(b: &[u8]) -> u64 {
    let mut a = [0u8; 8];
    a.copy_from_slice(&b[..8]);
    u64::from_le_bytes(a)
}

impl<'a> Validator<'a> {
    /// Strict: the `slashed` byte must be a canonical SSZ boolean.
    pub fn new(raw: &'a [u8]) -> R<Self> {
        let raw: &[u8; VALIDATOR_LEN] = raw.try_into().map_err(|_| Error::Ssz)?;
        if raw[88] > 1 {
            return Err(Error::Ssz);
        }
        Ok(Validator { raw })
    }
    pub fn pubkey(&self) -> &'a [u8; 48] {
        self.raw[0..48].try_into().unwrap()
    }
    pub fn effective_balance(&self) -> u64 {
        le64(&self.raw[80..88])
    }
    pub fn slashed(&self) -> bool {
        self.raw[88] == 1
    }
    pub fn activation_epoch(&self) -> u64 {
        le64(&self.raw[97..105])
    }
    pub fn exit_epoch(&self) -> u64 {
        le64(&self.raw[105..113])
    }
    pub fn htr(&self) -> H {
        let r = self.raw;
        let mut pk1 = Z;
        pk1[..16].copy_from_slice(&r[32..48]);
        let pk = hash2(r[0..32].try_into().unwrap(), &pk1);
        let wc: H = r[48..80].try_into().unwrap();
        let eb = chunk_bytes(&r[80..88]);
        let sl = chunk_bytes(&r[88..89]);
        let aee = chunk_bytes(&r[89..97]);
        let act = chunk_bytes(&r[97..105]);
        let ex = chunk_bytes(&r[105..113]);
        let wd = chunk_bytes(&r[113..121]);
        let a = hash2(&hash2(&pk, &wc), &hash2(&eb, &sl));
        let b = hash2(&hash2(&aee, &act), &hash2(&ex, &wd));
        hash2(&a, &b)
    }
}

/// `AttestationData` raw witness layout (128 B): slot 8 ‖ index 8 ‖ beacon_block_root 32 ‖ source.epoch 8 ‖
/// source.root 32 ‖ target.epoch 8 ‖ target.root 32 (all integers little-endian, i.e. SSZ serialization).
pub const ATT_DATA_LEN: usize = 128;

#[derive(Clone, Copy, Debug)]
pub struct AttData<'a> {
    pub raw: &'a [u8; ATT_DATA_LEN],
}

impl<'a> AttData<'a> {
    pub fn slot(&self) -> u64 {
        le64(&self.raw[0..8])
    }
    pub fn index(&self) -> u64 {
        le64(&self.raw[8..16])
    }
    pub fn beacon_block_root(&self) -> H {
        self.raw[16..48].try_into().unwrap()
    }
    pub fn source_epoch(&self) -> u64 {
        le64(&self.raw[48..56])
    }
    pub fn source_root(&self) -> H {
        self.raw[56..88].try_into().unwrap()
    }
    pub fn target_epoch(&self) -> u64 {
        le64(&self.raw[88..96])
    }
    pub fn target_root(&self) -> H {
        self.raw[96..128].try_into().unwrap()
    }
    pub fn htr(&self, zh: &Zh) -> H {
        let s = htr_checkpoint(self.source_epoch(), &self.source_root());
        let t = htr_checkpoint(self.target_epoch(), &self.target_root());
        let a = hash2(&chunk_bytes(&self.raw[0..8]), &chunk_bytes(&self.raw[8..16]));
        let b = hash2(&self.beacon_block_root(), &s);
        let c = hash2(&t, &Z);
        hash2(&hash2(&a, &b), &hash2(&c, &zh.0[1]))
    }
}

/// `BLSSignature` (Bytes96) root.
pub fn htr_bytes96(s: &[u8; 96]) -> H {
    let a = hash2(s[0..32].try_into().unwrap(), s[32..64].try_into().unwrap());
    let b = hash2(s[64..96].try_into().unwrap(), &Z);
    hash2(&a, &b)
}

/// Electra `IndexedAttestation.attesting_indices`: `List[ValidatorIndex, MAX_VALIDATORS_PER_COMMITTEE *
/// MAX_COMMITTEES_PER_SLOT = 131072]` → 32768 chunks → depth 15.
pub const ELECTRA_INDICES_DEPTH: u32 = 15;
pub const ELECTRA_MAX_INDICES: usize = 131_072;

/// `hash_tree_root(IndexedAttestation)` (Electra / Fulu type). `idx_le` is the SSZ serialization of the index list.
pub fn htr_indexed_attestation(idx_le: &[u8], n_idx: u64, data_root: &H, sig: &[u8; 96], zh: &Zh) -> R<H> {
    let ir = mix_len(&merkleize_bytes(idx_le, ELECTRA_INDICES_DEPTH, zh)?, n_idx);
    Ok(hash2(&hash2(&ir, data_root), &hash2(&htr_bytes96(sig), &Z)))
}

// ───────────────────────── multiproof (registry diff) ─────────────────────────

/// Recompute two roots (old / new leaf values) of a depth-`depth` tree from the same set of helper nodes.
/// `nodes` = (position, old, new), strictly ascending positions < 2^depth. Helpers are consumed in the order of
/// consensus-specs `get_helper_indices` (generalized indices sorted descending ⇒ bottom level first, right to left).
/// Every helper must be consumed exactly (the caller checks the iterator is exhausted).
pub fn multiproof_two<'h>(
    mut nodes: Vec<(u64, H, H)>,
    depth: u32,
    helpers: &mut impl Iterator<Item = &'h H>,
) -> R<(H, H)> {
    if nodes.is_empty() {
        return Err(Error::Ssz);
    }
    for _ in 0..depth {
        let mut next: Vec<(u64, H, H)> = Vec::with_capacity(nodes.len());
        let mut i = nodes.len();
        while i > 0 {
            i -= 1;
            let (p, o, w) = nodes[i];
            if p & 1 == 1 {
                if i > 0 && nodes[i - 1].0 == p - 1 {
                    let (_, lo, lw) = nodes[i - 1];
                    i -= 1;
                    next.push((p >> 1, hash2(&lo, &o), hash2(&lw, &w)));
                } else {
                    let h = helpers.next().ok_or(Error::Ssz)?;
                    next.push((p >> 1, hash2(h, &o), hash2(h, &w)));
                }
            } else {
                let h = helpers.next().ok_or(Error::Ssz)?;
                next.push((p >> 1, hash2(&o, h), hash2(&w, h)));
            }
        }
        next.reverse();
        nodes = next;
    }
    if nodes.len() != 1 || nodes[0].0 != 0 {
        return Err(Error::Ssz);
    }
    Ok((nodes[0].1, nodes[0].2))
}

/// Registry list depth: `VALIDATOR_REGISTRY_LIMIT = 2^40`.
pub const REGISTRY_DEPTH: u32 = 40;
