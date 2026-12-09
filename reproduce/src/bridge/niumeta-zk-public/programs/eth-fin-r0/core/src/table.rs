//! Registry accumulator A v2 and the member table (M0e §1.1 / §1.3, adopted into P3-B by user ruling 2026-11-09;
//! checks P-14 / P-15 / P-16).
//!
//! - Member predicate `M(v, E) := v.exit_epoch > E` (E = the view checkpoint epoch).
//! - Table record `ValidatorCompactV2` (129 B, big-endian):
//!   `be64(index) ‖ pk_x(48) ‖ pk_y(48) ‖ be64(effective_balance) ‖ be64(activation_epoch) ‖ be64(exit_epoch) ‖ u8(slashed)`.
//! - `table_shard_s = SHA256("NiuMeta_EthValTab_v1" ‖ be32(s) ‖ be32(cnt_s) ‖ rec…)`, shards of 2^16 table records;
//!   `table_root` = binary SHA-256 Merkle root over the shard digests (zero-padded to a power of two);
//!   `A = SHA256("NiuMeta_EthValAcc_v2" ‖ be64(n) ‖ ssz_registry_root ‖ be64(|T|) ‖ table_root ‖ be64(K.epoch) ‖ K.root)`.

use crate::bls::validate_pubkey_with_y;
use crate::g1acc::{pt_compress, pt_from_xy, pt_to_xy, Pt};
use crate::input::{Reader, Source};
use crate::sha::Stream;
use crate::ssz::{mix_len, multiproof_root, Merk, Validator, Zh, FAR_FUTURE_EPOCH, VALIDATORS_DEPTH, VALIDATOR_SSZ_LEN};
use crate::{Reject, R};
use alloc::vec;
use alloc::vec::Vec;

/// Table record length.
pub const REC_LEN: usize = 129;
/// Records per table shard.
pub const SHARD_RECS: usize = 1 << 16;
/// Shard digest domain.
pub const TAB_DOMAIN: &[u8] = b"NiuMeta_EthValTab_v1";
/// Accumulator domain (v2).
pub const ACC_DOMAIN: &[u8] = b"NiuMeta_EthValAcc_v2";

/// In-memory member record (only the fields that count, P3-B §2.2).
#[derive(Clone, Copy, Debug)]
pub struct Rec {
    /// validated affine public key
    pub pk: Pt,
    /// effective_balance (gwei)
    pub eb: u64,
    /// activation_epoch
    pub act: u64,
    /// exit_epoch
    pub exit: u64,
    /// slashed
    pub slashed: bool,
}

impl Rec {
    #[inline]
    fn active_at(&self, t: u64) -> bool {
        self.act <= t && t < self.exit
    }
}

/// Facts about a view checkpoint, taken from its SSZ state through a verified proof.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct RegistryFacts {
    /// checkpoint epoch
    pub epoch: u64,
    /// checkpoint root
    pub root: [u8; 32],
    /// registry length n
    pub n: u64,
    /// validators data root (pre length mix-in)
    pub data_root: [u8; 32],
    /// deposit_balance_to_consume
    pub dep_btc: u64,
    /// exit_balance_to_consume
    pub exit_btc: u64,
    /// consolidation_balance_to_consume
    pub cons_btc: u64,
    /// σ(V) = epoch(header(V.root).slot): the epoch of the view's state (V1.1.1 §2.4 drift Δ_d)
    pub state_epoch: u64,
}

impl RegistryFacts {
    /// `ssz_registry_root` = hash_tree_root(validators)
    pub fn ssz_registry_root(&self) -> [u8; 32] {
        mix_len(&self.data_root, self.n)
    }
}

/// A view `v(K)`: the member table of a proven-final checkpoint plus derived lookup structures.
pub struct View {
    /// registry facts of the checkpoint
    pub f: RegistryFacts,
    /// validator index of each table record (strictly ascending)
    pub idx: Vec<u32>,
    /// table records
    pub recs: Vec<Rec>,
    /// validator index → table position + 1 (0 = not a member); length n
    pub map: Vec<u32>,
    /// `w[d-1]` = W(f.epoch + d) for d = 1..=L_max (P-16: W only from the table)
    pub w: Vec<u128>,
    /// P_act: Σ effective_balance of members with `activation_epoch == FAR_FUTURE_EPOCH` (V1.1 §2.2.3)
    pub p_act: u128,
}

impl View {
    /// Total active balance W(t) for `t ∈ (E, E + L_max]`.
    pub fn w_at(&self, t: u64) -> R<u128> {
        let d = t.checked_sub(self.f.epoch).ok_or(Reject::View)?;
        if d == 0 || d > self.w.len() as u64 {
            return Err(Reject::View);
        }
        Ok(self.w[(d - 1) as usize])
    }
    /// Member record for validator index `i`, if any.
    #[inline]
    pub fn get(&self, i: u32) -> Option<&Rec> {
        let p = *self.map.get(i as usize)?;
        if p == 0 {
            None
        } else {
            Some(&self.recs[(p - 1) as usize])
        }
    }
    /// Is `rec` active at `t`? (exported for link counting)
    #[inline]
    pub fn active(rec: &Rec, t: u64) -> bool {
        rec.active_at(t)
    }
}

struct Builder {
    f: RegistryFacts,
    l_max: u64,
    idx: Vec<u32>,
    recs: Vec<Rec>,
    map: Vec<u32>,
    wdiff: Vec<i128>,
    p_act: u128,
}

impl Builder {
    fn new(f: RegistryFacts, l_max: u16, cap: usize) -> R<Self> {
        Self::with_map(f, l_max, cap, true)
    }
    fn with_map(f: RegistryFacts, l_max: u16, cap: usize, need_map: bool) -> R<Self> {
        if f.n >= (1u64 << 32) {
            return Err(Reject::RegistryTooLarge);
        }
        Ok(Self {
            f,
            l_max: l_max as u64,
            idx: Vec::with_capacity(cap),
            recs: Vec::with_capacity(cap),
            map: if need_map { vec![0u32; f.n as usize] } else { Vec::new() },
            wdiff: vec![0i128; l_max as usize + 1],
            p_act: 0,
        })
    }
    /// Append a member (index strictly ascending, < n, member predicate holds).
    #[inline(always)]
    fn push(&mut self, i: u64, r: Rec) -> R<()> {
        if i >= self.f.n || r.exit <= self.f.epoch {
            return Err(Reject::TableStructure);
        }
        if let Some(&last) = self.idx.last() {
            if i <= last as u64 {
                return Err(Reject::TableStructure);
            }
        }
        // W window: t ∈ [E+1, E+L], active iff act ≤ t < exit
        let e1 = self.f.epoch as u128 + 1;
        let lo = core::cmp::max(r.act as u128, e1);
        let hi = core::cmp::min(r.exit as u128, e1 + self.l_max as u128);
        if lo < hi {
            self.wdiff[(lo - e1) as usize] += r.eb as i128;
            self.wdiff[(hi - e1) as usize] -= r.eb as i128;
        }
        if r.act == FAR_FUTURE_EPOCH {
            self.p_act += r.eb as u128;
        }
        self.recs.push(r);
        self.idx.push(i as u32);
        if let Some(m) = self.map.get_mut(i as usize) {
            *m = self.recs.len() as u32;
        }
        Ok(())
    }
    fn finish(self) -> R<View> {
        if self.recs.is_empty() {
            return Err(Reject::TableStructure);
        }
        let mut w = Vec::with_capacity(self.l_max as usize);
        let mut acc: i128 = 0;
        for d in 0..self.l_max as usize {
            acc += self.wdiff[d];
            w.push(acc as u128);
        }
        Ok(View { f: self.f, idx: self.idx, recs: self.recs, map: self.map, w, p_act: self.p_act })
    }
}

fn be64(b: &[u8]) -> u64 {
    let mut a = [0u8; 8];
    a.copy_from_slice(&b[..8]);
    u64::from_be_bytes(a)
}

/// Shard digest helper.
struct TableHasher {
    t_len: u64,
    shard: u32,
    in_shard: usize,
    cur: Option<Stream>,
    merk: Merk,
}

fn ceil_log2(x: u64) -> u32 {
    if x <= 1 {
        0
    } else {
        64 - (x - 1).leading_zeros()
    }
}

impl TableHasher {
    fn new(t_len: u64) -> R<Self> {
        if t_len == 0 {
            return Err(Reject::TableStructure);
        }
        let shards = t_len.div_ceil(SHARD_RECS as u64);
        Ok(Self { t_len, shard: 0, in_shard: 0, cur: None, merk: Merk::new(ceil_log2(shards)) })
    }
    /// Absorb `k` consecutive serialized records (`b.len() == k·REC_LEN`) lying inside one shard.
    fn recs(&mut self, b: &[u8], k: usize) {
        if self.cur.is_none() {
            let done = self.shard as u64 * SHARD_RECS as u64;
            let cnt = core::cmp::min(SHARD_RECS as u64, self.t_len - done) as u32;
            let mut s = Stream::new();
            s.update(TAB_DOMAIN);
            s.update(&self.shard.to_be_bytes());
            s.update(&cnt.to_be_bytes());
            self.cur = Some(s);
        }
        if let Some(s) = self.cur.as_mut() {
            s.update(b);
        }
        self.in_shard += k;
        let done = self.shard as u64 * SHARD_RECS as u64 + self.in_shard as u64;
        if self.in_shard == SHARD_RECS || done == self.t_len {
            if let Some(s) = self.cur.take() {
                self.merk.push(&s.finish());
            }
            self.shard += 1;
            self.in_shard = 0;
        }
    }
    fn root(&self, zh: &Zh) -> [u8; 32] {
        self.merk.finish(zh)
    }
}

/// Records per hashing / input batch; divides [`SHARD_RECS`], so a batch never crosses a shard boundary.
const READ_BATCH: usize = 512;
const _: () = assert!(SHARD_RECS % READ_BATCH == 0);

/// Serialize a record (129 B).
#[inline]
pub fn serialize_rec(i: u32, r: &Rec, out: &mut [u8; REC_LEN]) {
    out[0..8].copy_from_slice(&(i as u64).to_be_bytes());
    out[8..104].copy_from_slice(&pt_to_xy(&r.pk));
    out[104..112].copy_from_slice(&r.eb.to_be_bytes());
    out[112..120].copy_from_slice(&r.act.to_be_bytes());
    out[120..128].copy_from_slice(&r.exit.to_be_bytes());
    out[128] = r.slashed as u8;
}

/// A v2 from its parts.
pub fn acc_v2(f: &RegistryFacts, t_len: u64, table_root: &[u8; 32]) -> [u8; 32] {
    let mut s = Stream::new();
    s.update(ACC_DOMAIN);
    s.update(&f.n.to_be_bytes());
    s.update(&f.ssz_registry_root());
    s.update(&t_len.to_be_bytes());
    s.update(table_root);
    s.update(&f.epoch.to_be_bytes());
    s.update(&f.root);
    s.finish()
}

/// A v2 of an in-memory view (serializes the table).
pub fn view_acc(v: &View, zh: &Zh) -> R<[u8; 32]> {
    let mut th = TableHasher::new(v.recs.len() as u64)?;
    let mut buf = vec![0u8; REC_LEN * READ_BATCH];
    let mut one = [0u8; REC_LEN];
    for (ci, ri) in v.idx.chunks(READ_BATCH).zip(v.recs.chunks(READ_BATCH)) {
        for (k, (i, r)) in ci.iter().zip(ri.iter()).enumerate() {
            serialize_rec(*i, r, &mut one);
            buf[k * REC_LEN..(k + 1) * REC_LEN].copy_from_slice(&one);
        }
        th.recs(&buf[..ci.len() * REC_LEN], ci.len());
    }
    Ok(acc_v2(&v.f, v.recs.len() as u64, &th.root(zh)))
}


/// Incremental mode: read `|T|` and the table records, enforce structure (M0e §1.1 “每份证明读取时”), and
/// return the view and its recomputed A (output as `prev_registry_accumulator`; L3 compares it to the head).
pub fn read_table<S: Source>(r: &mut Reader<S>, f: RegistryFacts, l_max: u16, zh: &Zh) -> R<(View, [u8; 32])> {
    let t_len = r.u64()?;
    if t_len == 0 || t_len > f.n {
        return Err(Reject::TableStructure);
    }
    let mut b = Builder::new(f, l_max, t_len as usize)?;
    let mut th = TableHasher::new(t_len)?;
    let mut buf = vec![0u8; REC_LEN * READ_BATCH];
    let mut left = t_len as usize;
    while left > 0 {
        let k = core::cmp::min(left, READ_BATCH);
        let chunk = &mut buf[..k * REC_LEN];
        r.fill(chunk)?;
        th.recs(chunk, k);
        for rec in chunk.chunks_exact(REC_LEN) {
            let i = be64(&rec[0..8]);
            let xy: &[u8; 96] = rec[8..104].try_into().map_err(|_| Reject::TableStructure)?;
            let slashed = match rec[128] {
                0 => false,
                1 => true,
                _ => return Err(Reject::TableStructure),
            };
            let pk = pt_from_xy(xy)?;
            b.push(i, Rec { pk, eb: be64(&rec[104..112]), act: be64(&rec[112..120]), exit: be64(&rec[120..128]), slashed })?;
        }
        left -= k;
    }
    let v = b.finish()?;
    let a = acc_v2(&v.f, t_len, &th.root(zh));
    Ok((v, a))
}

/// Rebind mode (`prev_registry_accumulator = 0`): stream the full SSZ validators list (n entries; each member is
/// followed by its affine `y`), recompute the SSZ data root (must equal `f.data_root`) and build the table.
pub fn rebind<S: Source>(r: &mut Reader<S>, f: RegistryFacts, l_max: u16, zh: &Zh) -> R<View> {
    let mut b = Builder::new(f, l_max, 0)?;
    let mut merk = Merk::new(VALIDATORS_DEPTH);
    let mut buf = [0u8; VALIDATOR_SSZ_LEN];
    for i in 0..f.n {
        r.fill(&mut buf)?;
        let v = Validator::decode(&buf)?;
        merk.push(&v.root(zh));
        if v.exit_epoch > f.epoch {
            let y = r.arr::<48>()?;
            let pk = pt_from_xy(&validate_pubkey_with_y(&v.pubkey, &y)?)?;
            b.push(i, rec_of(&v, pk))?;
        }
    }
    if merk.finish(zh) != f.data_root {
        return Err(Reject::Proof);
    }
    b.finish()
}

#[inline]
fn rec_of(v: &Validator, pk: Pt) -> Rec {
    Rec { pk, eb: v.effective_balance, act: v.activation_epoch, exit: v.exit_epoch, slashed: v.slashed }
}

/// Diff step Va → Vb (M0e §1.3). Reads the opened set and the multiproof helpers from the witness; returns `v(Vb)`.
///
/// Witness: `u32 |O|`, then per opened index ascending: `u64 i`, `old SSZ (121 B, only if i < n_a)`,
/// `new SSZ (121 B)`, `y (48 B, only if i ≥ n_a and M(new, E_b))`; then `u32 h` and `h` helper nodes in
/// `get_helper_indices` order for gindices `2^40 + i` under the validators data root.
pub fn diff<S: Source>(r: &mut Reader<S>, va: &View, fb: RegistryFacts, l_max: u16, zh: &Zh) -> R<View> {
    diff_ex(r, va, fb, l_max, zh, true)
}

/// [`diff`]; `need_map = false` skips the index→position map (the result is only hashed into A1, never looked up).
pub fn diff_ex<S: Source>(r: &mut Reader<S>, va: &View, fb: RegistryFacts, l_max: u16, zh: &Zh, need_map: bool) -> R<View> {
    let fa = va.f;
    if fb.epoch <= fa.epoch || fb.n < fa.n {
        return Err(Reject::DiffStructure);
    }
    let n_open = r.u32()? as usize;
    // opened entries: (i, old, new, pk for new members ≥ n_a)
    let mut opened: Vec<(u64, Option<Validator>, Validator, Option<Pt>)> = Vec::with_capacity(n_open);
    let mut buf = [0u8; VALIDATOR_SSZ_LEN];
    let mut prev: Option<u64> = None;
    let mut fresh = 0u64;
    for _ in 0..n_open {
        let i = r.u64()?;
        if i >= fb.n || prev.is_some_and(|p| i <= p) {
            return Err(Reject::DiffStructure);
        }
        prev = Some(i);
        let old = if i < fa.n {
            r.fill(&mut buf)?;
            Some(Validator::decode(&buf)?)
        } else {
            fresh += 1;
            None
        };
        r.fill(&mut buf)?;
        let new = Validator::decode(&buf)?;
        let mut pk = None;
        match &old {
            Some(o) if *o == new => return Err(Reject::DiffStructure), // O must be exactly the changed set (V1.1 §2.3.1-1)
            Some(o) => {
                // P-15: pubkey immutable; exit only FAR → finite (or unchanged)
                if o.pubkey != new.pubkey || !(o.exit_epoch == new.exit_epoch || o.exit_epoch == FAR_FUTURE_EPOCH) {
                    return Err(Reject::Monotonic);
                }
                // P-14: cross-check against T_a
                let in_tab = va.get(i as u32);
                let m_old = o.exit_epoch > fa.epoch;
                match (in_tab, m_old) {
                    (None, false) => {}
                    (Some(t), true) => {
                        if t.eb != o.effective_balance
                            || t.act != o.activation_epoch
                            || t.exit != o.exit_epoch
                            || t.slashed != o.slashed
                            || pt_compress(&t.pk)? != o.pubkey
                        {
                            return Err(Reject::CrossCheck);
                        }
                    }
                    _ => return Err(Reject::CrossCheck),
                }
            }
            None => {
                if new.exit_epoch > fb.epoch {
                    let y = r.arr::<48>()?;
                    pk = Some(pt_from_xy(&validate_pubkey_with_y(&new.pubkey, &y)?)?);
                }
            }
        }
        opened.push((i, old, new, pk));
    }
    // [n_a, n_b) ⊆ O (ascending, distinct, < n_b ⇒ count suffices)
    if fresh != fb.n - fa.n {
        return Err(Reject::DiffStructure);
    }
    let n_h = r.u32()? as usize;
    let mut helpers = Vec::with_capacity(n_h);
    for _ in 0..n_h {
        helpers.push(r.root()?);
    }
    // SSZ completeness: same helpers, old leaves → R_a data root, new leaves → R_b data root
    if !opened.is_empty() {
        let base = 1u64 << VALIDATORS_DEPTH;
        let mut old_l: Vec<(u64, [u8; 32])> = Vec::with_capacity(opened.len());
        let mut new_l: Vec<(u64, [u8; 32])> = Vec::with_capacity(opened.len());
        for (i, o, nw, _) in opened.iter().rev() {
            old_l.push((base + i, o.as_ref().map(|v| v.root(zh)).unwrap_or([0u8; 32])));
            new_l.push((base + i, nw.root(zh)));
        }
        if multiproof_root(&old_l, &helpers)? != fa.data_root || multiproof_root(&new_l, &helpers)? != fb.data_root {
            return Err(Reject::Proof);
        }
    } else if !helpers.is_empty() || fa.data_root != fb.data_root {
        return Err(Reject::Proof);
    }
    // merge T_a with O into T_b (guest-driven eviction of unopened records with exit ≤ E_b)
    let mut b = Builder::with_map(fb, l_max, va.recs.len() + fresh as usize, need_map)?;
    let mut j = 0usize;
    let push_opened = |b: &mut Builder, e: &(u64, Option<Validator>, Validator, Option<Pt>)| -> R<()> {
        let (i, _old, nw, pk) = e;
        if nw.exit_epoch > fb.epoch {
            let pk = match pk {
                Some(p) => *p,
                // i < n_a and member under E_b ⇒ member under E_a (P-15) ⇒ present in T_a (P-14 checked)
                None => va.get(*i as u32).ok_or(Reject::CrossCheck)?.pk,
            };
            b.push(*i, rec_of(nw, pk))?;
        }
        Ok(())
    };
    for (p, rec) in va.recs.iter().enumerate() {
        let i = va.idx[p] as u64;
        while j < opened.len() && opened[j].0 < i {
            push_opened(&mut b, &opened[j])?;
            j += 1;
        }
        if j < opened.len() && opened[j].0 == i {
            push_opened(&mut b, &opened[j])?;
            j += 1;
        } else if rec.exit > fb.epoch {
            b.push(i, *rec)?;
        }
    }
    while j < opened.len() {
        push_opened(&mut b, &opened[j])?;
        j += 1;
    }
    b.finish()
}
