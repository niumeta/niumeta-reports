//! Registry accumulator A v2 (member table) — P3-B §2.2 as revised by M0e §1.1 / §1.3 (user ruling 2026-11-09:
//! Q1 adopt, Q2 `exit_epoch > E`, Q3 P-15 reject ⇒ liveness only).
//!
//! * member predicate `M(v, E) := v.exit_epoch > E` (E = view checkpoint epoch);
//! * record `ValidatorCompactV2` (129 B, big-endian) = be64(index) ‖ pk_x 48 ‖ pk_y 48 ‖ be64(eb) ‖ be64(act) ‖
//!   be64(exit) ‖ u8(slashed);
//! * `table_shard_s = SHA256("NiuMeta_EthValTab_v1" ‖ be32(s) ‖ be32(cnt_s) ‖ recs)`, S = 2^16 records by table position;
//! * `table_root` = binary SHA-256 Merkle root over shard digests (padded with 32 zero bytes to a power of two);
//! * `A = SHA256("NiuMeta_EthValAcc_v2" ‖ be64(n) ‖ ssz_registry_root ‖ be64(|T|) ‖ table_root ‖ be64(K.epoch) ‖ K.root)`.

use crate::bls::{self, RawPk};
use crate::err::{Error, R};
use crate::params::FAR_FUTURE_EPOCH;
use crate::sha::{hash2, Sha256};
use crate::ssz::{self, Stream, Validator, Zh, H, REGISTRY_DEPTH, VALIDATOR_LEN, Z};
use crate::wire::Rd;
use alloc::vec::Vec;

pub const REC_LEN: usize = 129;
pub const SHARD: usize = 1 << 16;
/// Upper bound on the registry length this guest accepts (positions are u32).
pub const MAX_N: u64 = u32::MAX as u64;

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct Rec {
    pub index: u64,
    pub pk: RawPk,
    pub eb: u64,
    pub act: u64,
    pub exit: u64,
    pub slashed: bool,
}

#[inline]
fn be64(b: &[u8]) -> u64 {
    u64::from_be_bytes(b[..8].try_into().unwrap())
}

impl Rec {
    pub fn to_bytes(&self) -> [u8; REC_LEN] {
        let mut o = [0u8; REC_LEN];
        self.write_bytes(&mut o);
        o
    }

    /// Serialize into `o` (exactly 129 bytes).
    pub fn write_bytes(&self, o: &mut [u8]) {
        o[0..8].copy_from_slice(&self.index.to_be_bytes());
        o[8..104].copy_from_slice(&bls::raw_to_be(&self.pk));
        o[104..112].copy_from_slice(&self.eb.to_be_bytes());
        o[112..120].copy_from_slice(&self.act.to_be_bytes());
        o[120..128].copy_from_slice(&self.exit.to_be_bytes());
        o[128] = self.slashed as u8;
    }

    /// Parse a table record (structure only; coordinates are trusted by induction, M0e §1.4).
    pub fn parse(b: &[u8]) -> R<Self> {
        if b[128] > 1 {
            return Err(Error::Table);
        }
        Ok(Rec {
            index: be64(&b[0..8]),
            pk: bls::raw_from_be(b[8..104].try_into().unwrap()),
            eb: be64(&b[104..112]),
            act: be64(&b[112..120]),
            exit: be64(&b[120..128]),
            slashed: b[128] == 1,
        })
    }

    /// rec(v) with coordinates supplied separately.
    pub fn from_validator(index: u64, v: &Validator, pk: RawPk) -> Self {
        Rec {
            index,
            pk,
            eb: v.effective_balance(),
            act: v.activation_epoch(),
            exit: v.exit_epoch(),
            slashed: v.slashed(),
        }
    }
}

#[inline]
pub fn is_member(exit_epoch: u64, view_epoch: u64) -> bool {
    exit_epoch > view_epoch
}

fn root_of_digests(mut d: Vec<H>) -> R<H> {
    if d.is_empty() {
        return Err(Error::Table);
    }
    let n = d.len().next_power_of_two();
    d.resize(n, Z);
    Ok(ssz::merkle_pow2(&mut d))
}

/// table_root over raw record bytes (`|T|·129` bytes, hashed as given).
pub fn table_root_bytes(recs: &[u8]) -> R<H> {
    let ntab = recs.len() / REC_LEN;
    let mut dig = Vec::with_capacity(ntab.div_ceil(SHARD));
    for (s, sh) in recs.chunks(SHARD * REC_LEN).enumerate() {
        let mut h = Sha256::new();
        h.update(b"NiuMeta_EthValTab_v1");
        h.update(&(s as u32).to_be_bytes());
        h.update(&((sh.len() / REC_LEN) as u32).to_be_bytes());
        h.update(sh);
        dig.push(h.finalize());
    }
    root_of_digests(dig)
}

pub fn table_root_recs(recs: &[Rec]) -> R<H> {
    // Serialize 64 records (64 × 129 = 8256 B = 129 SHA blocks) at a time into one reused buffer and hash it with a
    // single `update`, so almost every block takes the direct (unbuffered) compression path; no table-sized copy.
    const BATCH: usize = 64;
    let mut buf = alloc::vec![0u8; BATCH * REC_LEN];
    let mut dig = Vec::with_capacity(recs.len().div_ceil(SHARD));
    for (s, sh) in recs.chunks(SHARD).enumerate() {
        let mut h = Sha256::new();
        h.update(b"NiuMeta_EthValTab_v1");
        h.update(&(s as u32).to_be_bytes());
        h.update(&(sh.len() as u32).to_be_bytes());
        for blk in sh.chunks(BATCH) {
            for (k, r) in blk.iter().enumerate() {
                r.write_bytes(&mut buf[k * REC_LEN..(k + 1) * REC_LEN]);
            }
            h.update(&buf[..blk.len() * REC_LEN]);
        }
        dig.push(h.finalize());
    }
    root_of_digests(dig)
}

pub fn accumulator(n: u64, ssz_root: &H, ntab: u64, table_root: &H, epoch: u64, root: &H) -> H {
    let mut h = Sha256::new();
    h.update(b"NiuMeta_EthValAcc_v2");
    h.update(&n.to_be_bytes());
    h.update(ssz_root);
    h.update(&ntab.to_be_bytes());
    h.update(table_root);
    h.update(&epoch.to_be_bytes());
    h.update(root);
    h.finalize()
}

/// A registry view v(K): the canonical member table T(K) plus derived lookup structures.
pub struct Registry {
    pub epoch: u64,
    pub root: H,
    pub n: u64,
    pub ssz_root: H,
    pub recs: Vec<Rec>,
    /// A v2 of this view; `None` until needed (V1.2 §11.5 item 4: intermediate views are never hashed —
    /// only the table read (prev_registry_accumulator) and the proof's last view (A1) are)
    pub acc: Option<H>,
}

impl Registry {
    fn finish(epoch: u64, root: H, n: u64, ssz_root: H, recs: Vec<Rec>) -> R<Self> {
        crate::mark("tab_hash", true);
        let tr = table_root_recs(&recs)?;
        crate::mark("tab_hash", false);
        let acc = Some(accumulator(n, &ssz_root, recs.len() as u64, &tr, epoch, &root));
        Ok(Registry { epoch, root, n, ssz_root, recs, acc })
    }

    /// Incremental mode: read T(K) as given (M0e §1.1 read checks: indices strictly increasing and < n,
    /// `exit_epoch > K.epoch`, slashed ∈ {0, 1}); A is recomputed and becomes `prev_registry_accumulator`.
    /// `n` and `ssz_root` come from the view's state opening (§2.2: never from the witness).
    pub fn read_table(r: &mut Rd, epoch: u64, root: H, n: u64, ssz_root: H) -> R<Self> {
        let ntab = r.u64()?;
        // ① |T| ≥ 1 (ntab > n would violate ②; rejected here before allocating)
        if ntab == 0 || ntab > n {
            return Err(Error::Table);
        }
        let raw = r.take_n(ntab, REC_LEN)?;
        let mut recs = Vec::with_capacity(ntab as usize);
        let mut prev: Option<u64> = None;
        for b in raw.chunks_exact(REC_LEN) {
            let rec = Rec::parse(b)?;
            // ⑤ coordinates < p (no curve / subgroup check on read, §2.2.2)
            if !bls::fp_canonical_be(&b[8..56]) || !bls::fp_canonical_be(&b[56..104]) {
                return Err(Error::Table);
            }
            if rec.index >= n || prev.is_some_and(|p| rec.index <= p) || !is_member(rec.exit, epoch) {
                return Err(Error::Table);
            }
            prev = Some(rec.index);
            recs.push(rec);
        }
        crate::mark("tab_hash", true);
        let tr = table_root_bytes(raw)?;
        crate::mark("tab_hash", false);
        let acc = Some(accumulator(n, &ssz_root, ntab, &tr, epoch, &root));
        Ok(Registry { epoch, root, n, ssz_root, recs, acc })
    }

    /// Rebind mode (`prev_registry_accumulator = 0`): the full SSZ validator list is hashed and must equal the
    /// state's `validators` field root; members get their coordinates checked (§2.2 record constraint).
    pub fn rebind(r: &mut Rd, epoch: u64, root: H, n: u64, ssz_root: H, zh: &Zh) -> R<Self> {
        let vals = r.take_n(n, VALIDATOR_LEN)?;
        let nmem = r.u64()?;
        let coords = r.take_n(nmem, 96)?;
        crate::mark("rebind_scan", true);
        let mut st = Stream::new();
        let mut recs = Vec::with_capacity(nmem as usize);
        let mut ci = coords.chunks_exact(96);
        for (i, vb) in vals.chunks_exact(VALIDATOR_LEN).enumerate() {
            let v = Validator::new(vb)?;
            st.push(v.htr());
            if is_member(v.exit_epoch(), epoch) {
                let xy: &[u8; 96] = ci.next().ok_or(Error::Wire)?.try_into().unwrap();
                let pk = bls::check_pk(xy, v.pubkey())?;
                recs.push(Rec::from_validator(i as u64, &v, pk));
            }
        }
        crate::mark("rebind_scan", false);
        if ci.next().is_some() {
            return Err(Error::Wire);
        }
        let data_root = st.finish(REGISTRY_DEPTH, zh)?;
        if ssz::mix_len(&data_root, n) != ssz_root {
            return Err(Error::RegistryRoot);
        }
        if recs.is_empty() {
            return Err(Error::Table);
        }
        Ok(Registry { epoch, root, n, ssz_root, recs, acc: None })
    }

    /// View switch Va → Vb (M0e §1.3 §2.3′). `self` = T_a. `(eb_epoch, eb_root, ssz_root_b)` from the opened Vb state.
    /// `n_b` / `ssz_root_b` come from the V_b state opening.
    pub fn diff(&self, r: &mut Rd, eb_epoch: u64, eb_root: H, n_b: u64, ssz_root_b: H) -> R<Self> {
        let ea = self.epoch;
        let n_a = self.n;
        if n_b < n_a || eb_epoch <= ea {
            return Err(Error::DiffShape);
        }
        let nopen = r.u32()? as usize;
        // opened entries: (index, old (None for i ≥ n_a), new, coords for new members i ≥ n_a)
        struct Op<'a> {
            i: u64,
            old: Option<Validator<'a>>,
            new: Validator<'a>,
            xy: Option<&'a [u8; 96]>,
        }
        let mut ops: Vec<Op> = Vec::with_capacity(nopen);
        let mut prev: Option<u64> = None;
        for _ in 0..nopen {
            let i = r.u64()?;
            if i >= n_b || prev.is_some_and(|p| i <= p) {
                return Err(Error::DiffShape);
            }
            prev = Some(i);
            let old = if i < n_a { Some(Validator::new(r.take(VALIDATOR_LEN)?)?) } else { None };
            let new = Validator::new(r.take(VALIDATOR_LEN)?)?;
            // §2.3.1 ①: O is exactly the changed set — an unchanged opened index ⇒ reject
            if old.is_some_and(|o| o.raw == new.raw) {
                return Err(Error::DiffShape);
            }
            let xy = if i >= n_a && is_member(new.exit_epoch(), eb_epoch) { Some(r.arr::<96>()?) } else { None };
            ops.push(Op { i, old, new, xy });
        }
        let nhelp = r.u32()? as usize;
        let helpers = r.take_n(nhelp as u64, 32)?;
        // [n_a, n_b) ⊆ O
        let new_cnt = ops.iter().filter(|o| o.i >= n_a).count() as u64;
        if new_cnt != n_b - n_a {
            return Err(Error::DiffShape);
        }
        // 1. SSZ completeness: same helpers, old leaves → R_a, new leaves → R_b
        if ops.is_empty() {
            if n_b != n_a || ssz_root_b != self.ssz_root || nhelp != 0 {
                return Err(Error::RegistryRoot);
            }
        } else {
            let nodes: Vec<(u64, H, H)> =
                ops.iter().map(|o| (o.i, o.old.map_or(Z, |v| v.htr()), o.new.htr())).collect();
            let mut it = helpers.chunks_exact(32).map(|c| <&H>::try_from(c).unwrap());
            crate::mark("diff_mproof", true);
            let (ra, rb) = ssz::multiproof_two(nodes, REGISTRY_DEPTH, &mut it)?;
            crate::mark("diff_mproof", false);
            if it.next().is_some() {
                return Err(Error::Wire);
            }
            if hash2(&ra, &ssz::chunk_u64(n_a)) != self.ssz_root || hash2(&rb, &ssz::chunk_u64(n_b)) != ssz_root_b {
                return Err(Error::RegistryRoot);
            }
        }
        // 3. P-15 / 4. P-14 on opened i < n_a (needs the table position of i, found by the merge scan below)
        // 5. merge T_a with O into T_b
        crate::mark("diff_merge", true);
        let mut out: Vec<Rec> = Vec::with_capacity(self.recs.len() + ops.len());
        let mut ti = 0usize;
        let t = &self.recs;
        for o in &ops {
            // carry unopened table records with index < o.i
            while ti < t.len() && t[ti].index < o.i {
                if is_member(t[ti].exit, eb_epoch) {
                    out.push(t[ti]);
                }
                ti += 1;
            }
            let in_ta = ti < t.len() && t[ti].index == o.i;
            let new_member = is_member(o.new.exit_epoch(), eb_epoch);
            match o.old {
                Some(old) => {
                    // P-15
                    if old.pubkey() != o.new.pubkey() {
                        return Err(Error::DiffMonotonic);
                    }
                    if !(old.exit_epoch() == o.new.exit_epoch() || old.exit_epoch() == FAR_FUTURE_EPOCH) {
                        return Err(Error::DiffMonotonic);
                    }
                    // P-14
                    if in_ta != is_member(old.exit_epoch(), ea) {
                        return Err(Error::DiffCrossCheck);
                    }
                    if in_ta {
                        let tr = &t[ti];
                        let want = Rec::from_validator(o.i, &old, tr.pk);
                        if *tr != want || bls::compress_raw(&tr.pk) != *old.pubkey() {
                            return Err(Error::DiffCrossCheck);
                        }
                    }
                    if new_member {
                        if !in_ta {
                            // unreachable under P-15 (a non-member's exit is finite ≤ E_a < E_b); defensive
                            return Err(Error::DiffMonotonic);
                        }
                        let nr = Rec::from_validator(o.i, &o.new, t[ti].pk);
                        out.push(nr);
                    }
                }
                None => {
                    if in_ta {
                        return Err(Error::DiffCrossCheck); // i ≥ n_a can never be in T_a (read check i < n_a)
                    }
                    if new_member {
                        let xy = o.xy.ok_or(Error::Wire)?;
                        let pk = bls::check_pk(xy, o.new.pubkey())?;
                        let nr = Rec::from_validator(o.i, &o.new, pk);
                        out.push(nr);
                    }
                }
            }
            if in_ta {
                ti += 1;
            }
        }
        while ti < t.len() {
            if is_member(t[ti].exit, eb_epoch) {
                out.push(t[ti]);
            }
            ti += 1;
        }
        crate::mark("diff_merge", false);
        if out.is_empty() {
            return Err(Error::Table);
        }
        Ok(Registry { epoch: eb_epoch, root: eb_root, n: n_b, ssz_root: ssz_root_b, recs: out, acc: None })
    }

    /// A v2 of this view, hashing the table on first use.
    pub fn accumulator(&mut self) -> R<H> {
        if let Some(a) = self.acc {
            return Ok(a);
        }
        crate::mark("tab_hash", true);
        let tr = table_root_recs(&self.recs)?;
        crate::mark("tab_hash", false);
        let a = accumulator(self.n, &self.ssz_root, self.recs.len() as u64, &tr, self.epoch, &self.root);
        self.acc = Some(a);
        Ok(a)
    }

    /// Host-side constructor from an already-canonical table (not used by the guest).
    pub fn from_parts(epoch: u64, root: H, n: u64, ssz_root: H, recs: Vec<Rec>) -> R<Self> {
        Self::finish(epoch, root, n, ssz_root, recs)
    }

    /// P_act(V) = Σ_{r ∈ T, activation_epoch = FAR} effective_balance (§2.2.3).
    pub fn p_act(&self) -> u128 {
        self.recs.iter().filter(|r| r.act == FAR_FUTURE_EPOCH).map(|r| r.eb as u128).sum()
    }

    /// Dense index → table position map (u32::MAX = not a member).
    pub fn positions(&self) -> Vec<u32> {
        let mut pos = alloc::vec![u32::MAX; self.n as usize];
        for (k, r) in self.recs.iter().enumerate() {
            pos[r.index as usize] = k as u32;
        }
        pos
    }

    /// W(t) for t = E + Δ, Δ = 0..=l_max: Σ_T eb · [act ≤ t < exit] (includes slashed, P-6). One pass, difference array.
    pub fn w_window(&self, l_max: u16) -> Vec<u128> {
        let e = self.epoch;
        let lm = l_max as u64;
        let mut d = alloc::vec![0i128; l_max as usize + 2];
        for r in &self.recs {
            // t ∈ [max(act, E+1), min(exit, E+L+1))  (exit > E by membership)
            let lo = core::cmp::max(r.act, e.saturating_add(1));
            let hi = core::cmp::min(r.exit, e.saturating_add(lm + 1));
            if lo < hi {
                d[(lo - e) as usize] += r.eb as i128;
                d[(hi - e) as usize] -= r.eb as i128;
            }
        }
        let mut w = alloc::vec![0u128; l_max as usize + 1];
        let mut acc: i128 = 0;
        for k in 0..=l_max as usize {
            acc += d[k];
            w[k] = acc as u128;
        }
        w
    }
}
