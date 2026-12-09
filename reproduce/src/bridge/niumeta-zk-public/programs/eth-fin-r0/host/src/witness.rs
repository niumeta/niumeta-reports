//! Assembler for implementation B (P3-B V1.1 §4.1 / §5.4 / §5.5; untrusted): builds the semantic witness from a
//! raw data snapshot by the canonical rules — greedy-earliest checkpoint sequence (R3), shortest passing prefix of
//! the leaf-sorted attestation universe (R4), transfers by the guest's own view rule (§2.1.2) — and encodes it in
//! this implementation's byte layout (`core::run` doc).

use crate::beacon::{exec_from_bootstrap, link_attestations, load_committees, load_json, IndexedAtt};
use crate::state::State;
use crate::tree::{helpers, Tree};
use niumeta_eth_fin_r0_core::params::{Fork, Params, PROFILE_E};
use niumeta_eth_fin_r0_core::run::MAGIC;
use niumeta_eth_fin_r0_core::sha::{h64, sha};
use niumeta_eth_fin_r0_core::link::{churn_e, threshold_holds};
use niumeta_eth_fin_r0_core::ssz::{
    attester_domain, body_g, depth_of, signing_root, state_g, sub_gindex, Header, Validator, Zh, FAR_FUTURE_EPOCH,
    VALIDATORS_DEPTH,
};
use niumeta_eth_fin_r0_core::viewpolicy::{transfer_before_link, Cp, Phi};
use std::collections::HashMap;
use std::path::{Path, PathBuf};

/// Mainnet fork schedule (consensus-specs configs/mainnet.yaml): Electra 364032, Fulu 411392. Gloas not scheduled.
pub fn mainnet_params(t_bps: u16, l_max: u16) -> Params {
    Params {
        gvr: hex::decode("4b363db94e286120d76eb905340fdd4e54bfe9f06bf33ff6cf5ad27f511bfe95").unwrap().try_into().unwrap(),
        threshold_bps: t_bps,
        l_max,
        forks: vec![
            Fork { version: [5, 0, 0, 0], epoch: 364032, profile: PROFILE_E },
            Fork { version: [6, 0, 0, 0], epoch: 411392, profile: PROFILE_E },
        ],
    }
}

#[derive(Default)]
pub struct W(pub Vec<u8>);
impl W {
    pub fn u8(&mut self, v: u8) {
        self.0.push(v)
    }
    pub fn u16(&mut self, v: u16) {
        self.0.extend_from_slice(&v.to_le_bytes())
    }
    pub fn u32(&mut self, v: u32) {
        self.0.extend_from_slice(&v.to_le_bytes())
    }
    pub fn u64(&mut self, v: u64) {
        self.0.extend_from_slice(&v.to_le_bytes())
    }
    pub fn b(&mut self, v: &[u8]) {
        self.0.extend_from_slice(v)
    }
}

pub fn put_params(w: &mut W, p: &Params) {
    w.b(&p.gvr);
    w.u16(p.threshold_bps);
    w.u16(p.l_max);
    w.u8(p.forks.len() as u8);
    for f in &p.forks {
        w.b(&f.version);
        w.u64(f.epoch);
        w.u8(f.profile);
    }
}

impl State {
    /// Header of the block whose post-state this is (latest_block_header with state_root filled in).
    pub fn header(&self) -> Header {
        let hb = &self.raw[64..176];
        Header {
            slot: u64::from_le_bytes(hb[0..8].try_into().unwrap()),
            proposer_index: u64::from_le_bytes(hb[8..16].try_into().unwrap()),
            parent_root: hb[16..48].try_into().unwrap(),
            state_root: self.root,
            body_root: hb[80..112].try_into().unwrap(),
        }
    }
}

fn put_header(w: &mut W, h: &Header) {
    w.u64(h.slot);
    w.u64(h.proposer_index);
    w.b(&h.parent_root);
    w.b(&h.state_root);
    w.b(&h.body_root);
}

/// Checkpoint opening (see `core::run::read_open`).
pub fn put_open(w: &mut W, st: &State, ancs: &[Cp], registry: bool, m: Mut, zh: &Zh) {
    put_header(w, &st.header());
    w.b(&st.fork_prev);
    w.u64(st.fork_epoch);
    let mut idx = vec![state_g::GVR, state_g::SLOT, state_g::FORK];
    if registry {
        w.u64(st.n);
        w.b(&st.data_root());
        w.u64(st.dep_btc);
        w.u64(st.exit_btc);
        w.u64(st.cons_btc);
        idx.extend([state_g::VALIDATORS, state_g::DEPOSIT_BTC, state_g::EXIT_BTC, state_g::CONSOLIDATION_BTC]);
    }
    let self_root = st.header().root(zh);
    for (ae, ar) in ancs {
        if *ar == self_root {
            continue; // V1.1.1 same-root segment: nothing opened
        }
        let g = sub_gindex(state_g::BLOCK_ROOTS, 13, (ae * 32) % 8192);
        if !idx.contains(&g) {
            idx.push(g);
        }
    }
    let mut hs = helpers(&idx, |g| st.node(g, zh));
    if m == Mut::BadBlockRoot && !ancs.is_empty() {
        hs[0][0] ^= 1;
    }
    w.u32(hs.len() as u32);
    for h in hs {
        w.b(&h);
    }
}

/// Affine y (big-endian) of compressed pubkeys, via blst (parallel).
pub fn ys(pks: &[[u8; 48]]) -> Vec<[u8; 48]> {
    let threads = 16usize;
    let chunk = pks.len().div_ceil(threads).max(1);
    let mut out = vec![[0u8; 48]; pks.len()];
    std::thread::scope(|s| {
        for (src, dst) in pks.chunks(chunk).zip(out.chunks_mut(chunk)) {
            s.spawn(move || {
                for (p, y) in src.iter().zip(dst.iter_mut()) {
                    let pk = blst::min_pk::PublicKey::from_bytes(p).expect("blst decompress");
                    y.copy_from_slice(&pk.serialize()[48..96]);
                }
            });
        }
    });
    out
}

/// Members of v(K) (exit > E), as (index, validator).
pub fn members(st: &State, epoch: u64) -> Vec<(u64, Validator)> {
    (0..st.n).map(|i| (i, st.validator(i))).filter(|(_, v)| v.exit_epoch > epoch).collect()
}

/// Table record (129 B), host-side independent encoder.
pub fn host_rec(i: u64, v: &Validator, y: &[u8; 48]) -> [u8; 129] {
    let mut r = [0u8; 129];
    r[0..8].copy_from_slice(&i.to_be_bytes());
    r[8..56].copy_from_slice(&v.pubkey);
    r[8] &= 0x1f;
    r[56..104].copy_from_slice(y);
    r[104..112].copy_from_slice(&v.effective_balance.to_be_bytes());
    r[112..120].copy_from_slice(&v.activation_epoch.to_be_bytes());
    r[120..128].copy_from_slice(&v.exit_epoch.to_be_bytes());
    r[128] = v.slashed as u8;
    r
}

/// Third, host-side computation of A v2 directly from a full state (M0e §1.4 “第三份独立工具”).
pub fn host_acc(st: &State, epoch: u64, root: &[u8; 32], zh: &Zh) -> ([u8; 32], usize) {
    let mem = members(st, epoch);
    let pks: Vec<[u8; 48]> = mem.iter().map(|(_, v)| v.pubkey).collect();
    let y = ys(&pks);
    let recs: Vec<[u8; 129]> = mem.iter().zip(y.iter()).map(|((i, v), y)| host_rec(*i, v, y)).collect();
    let mut leaves = Vec::new();
    for (s, sh) in recs.chunks(1 << 16).enumerate() {
        let mut parts: Vec<&[u8]> = vec![b"NiuMeta_EthValTab_v1"];
        let sb = (s as u32).to_be_bytes();
        let cb = (sh.len() as u32).to_be_bytes();
        parts.push(&sb);
        parts.push(&cb);
        for r in sh {
            parts.push(r);
        }
        leaves.push(sha(&parts));
    }
    let mut d = 0;
    while (1usize << d) < leaves.len() {
        d += 1;
    }
    let troot = Tree::new(leaves, d, zh).root();
    let ssz_root = h64(&st.data_root(), &niumeta_eth_fin_r0_core::ssz::chunk_u64(st.n));
    let a = sha(&[
        b"NiuMeta_EthValAcc_v2",
        &st.n.to_be_bytes(),
        &ssz_root,
        &(recs.len() as u64).to_be_bytes(),
        &troot,
        &epoch.to_be_bytes(),
        root,
    ]);
    (a, recs.len())
}

/// Mutations for negative tests (P3-B §4.3 item 3 incl. the V1.1 additions; M0e §4).
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Mut {
    None,
    SigFlip,
    SigSwap,
    DupAtt,
    WrongSource,
    SlotEpoch,
    InactiveSigner,
    DropSigner,
    TableDropMember,
    TableDupRecord,
    TableStale,
    DiffOmit,
    DiffPubkey,
    DiffRevive,
    /// shortest passing prefix minus its last attestation (S just below the bound)
    BelowThreshold,
    LeafOrder,
    ExecNumber,
    ProfileG,
    CommitteeIndex,
    /// transfer flag set although the rule forbids a transfer (voluntary switch)
    TransferUnforced,
    /// transfer flag cleared although the rule forces one
    TransferSkipped,
    /// an unchanged index added to the opened set
    DiffUnchanged,
    /// corrupted block_roots branch on a segment
    BadBlockRoot,
    /// V_init epoch not below C0 (table mode)
    VinitNotOlder,
    /// non-adjacent (2-finality) chain: link targets skip an epoch so no checkpoint enters Φ
    SkipEpoch,
    /// V_init opening from a forged state whose `slot` field ≠ `header.slot` (root-consistent forgery)
    StateSlotMismatch,
    /// transfer diff: a new SSZ Validator with `slashed` byte = 2
    SszBool2,
    /// link 1 gets an extra attestation over {a, b} with table pk_b = −pk_a (aggregate key = infinity)
    AggInfinity,
    /// table mode with |T| = 0
    TableEmpty,
    /// C0 epoch = 2^58
    EpochHuge,
    /// link 1 S raised (one signer's table effective_balance) to meet the drift bound exactly
    DriftEdgePass,
    /// same, 1 gwei short
    DriftEdgeFail,
    /// table record of a member that signs nowhere made off-curve (y + 1, still < p): accepted, A0 differs
    OffCurveSilent,
    /// same for a member that signs in link 1: rejected (aggregate key wrong)
    OffCurveSigner,
}

pub struct Build {
    pub raw: PathBuf,
    pub c0: u64,
    pub c1: u64,
    /// `Some(epoch)` = table mode with that V_init; `None` = rebind
    pub v_init: Option<u64>,
    /// "rule" (R4) or "full" (non-normative cost comparison)
    pub select: String,
    pub params: Params,
    pub mutation: Mut,
}

struct Ctx {
    zh: Zh,
    raw: PathBuf,
    states: HashMap<u64, State>,
    /// slot → (block root, header) of the snapshot chain
    chain: Vec<(u64, [u8; 32])>,
    ycache: HashMap<[u8; 48], [u8; 48]>,
}

impl Ctx {
    fn state(&mut self, e: u64) -> &State {
        if !self.states.contains_key(&e) {
            let b = std::fs::read(self.raw.join(format!("state_e{e}.ssz"))).unwrap_or_else(|_| panic!("state_e{e}.ssz"));
            let st = State::load(b, &self.zh);
            eprintln!("state e{e}: slot {} n {} root {}", st.slot, st.n, hex::encode(st.root));
            self.states.insert(e, st);
        }
        &self.states[&e]
    }
    /// R3: block root at `start_slot(t)` on the snapshot chain (empty slot ⇒ latest earlier block)
    fn root_at(&self, epoch: u64) -> [u8; 32] {
        let s = epoch * 32;
        self.chain.iter().rev().find(|(sl, _)| *sl <= s).expect("snapshot covers slot").1
    }
    fn y(&mut self, pk: &[u8; 48]) -> [u8; 48] {
        if let Some(y) = self.ycache.get(pk) {
            return *y;
        }
        let y = ys(std::slice::from_ref(pk))[0];
        self.ycache.insert(*pk, y);
        y
    }
}

fn load_chain(raw: &Path) -> Vec<(u64, [u8; 32])> {
    let mut v = Vec::new();
    for e in std::fs::read_dir(raw.join("blocks")).unwrap() {
        let p = e.unwrap().path();
        let n = p.file_name().unwrap().to_string_lossy().to_string();
        if let Some(sl) = n.strip_suffix(".hdr.json") {
            let j = load_json(&p);
            v.push((sl.parse::<u64>().unwrap(), crate::beacon::hex32(&j["data"]["root"])));
        }
    }
    v.sort();
    v
}

fn put_att(w: &mut W, a: &IndexedAtt) {
    w.u32(a.indices.len() as u32);
    for i in &a.indices {
        w.u64(*i);
    }
    w.u64(a.data.slot);
    w.u64(a.data.index);
    w.b(&a.data.beacon_block_root);
    w.u64(a.data.source.0);
    w.b(&a.data.source.1);
    w.u64(a.data.target.0);
    w.b(&a.data.target.1);
    w.b(&a.sig);
    // signature y hint (uncompressed encoding bytes 96..192); garbage if undecodable (guest rejects)
    match blst::min_pk::Signature::from_bytes(&a.sig) {
        Ok(s) => w.b(&s.serialize()[96..192]),
        Err(_) => w.b(&[0u8; 96]),
    }
}

/// Diff section Va → Vb (transfer content; O = exactly the changed ∪ new indices, §2.3.1).
fn put_diff(w: &mut W, sa: &State, sb: &State, eb: u64, zh: &Zh, m: Mut) {
    let mut opened: Vec<u64> = (0..sa.n).filter(|&i| sa.validator_raw(i) != sb.validator_raw(i)).collect();
    opened.extend(sa.n..sb.n);
    if m == Mut::DiffUnchanged {
        let u = (0..sa.n).find(|i| !opened.contains(i)).unwrap();
        opened.push(u);
        opened.sort_unstable();
    }
    let fresh: Vec<u64> = (sa.n..sb.n).filter(|&i| sb.validator(i).exit_epoch > eb).collect();
    let fpk: Vec<[u8; 48]> = fresh.iter().map(|&i| sb.validator(i).pubkey).collect();
    let fy: HashMap<u64, [u8; 48]> = fresh.iter().copied().zip(ys(&fpk)).collect();
    eprintln!("transfer diff: n_a {} n_b {} opened {} fresh members {}", sa.n, sb.n, opened.len(), fresh.len());
    let mut helper_set = opened.clone();
    if m == Mut::DiffOmit && !opened.is_empty() {
        opened.remove(0);
        helper_set = opened.clone();
    }
    w.u32(opened.len() as u32);
    for (k, &i) in opened.iter().enumerate() {
        w.u64(i);
        if i < sa.n {
            w.b(sa.validator_raw(i));
        }
        let mut nb = *sb.validator_raw(i);
        if k == 0 && m == Mut::DiffPubkey {
            nb[5] ^= 1;
        }
        if k == 0 && m == Mut::SszBool2 {
            nb[88] = 2;
        }
        if k == 0 && m == Mut::DiffRevive {
            nb[105..113].copy_from_slice(&u64::MAX.to_le_bytes());
        }
        w.b(&nb);
        if i >= sa.n && sb.validator(i).exit_epoch > eb {
            w.b(&fy[&i]);
        }
    }
    let g: Vec<u64> = helper_set.iter().map(|i| (1u64 << VALIDATORS_DEPTH) + i).collect();
    let hs = helpers(&g, |x| sb.vtree.node(x, zh));
    w.u32(hs.len() as u32);
    for h in hs {
        w.b(&h);
    }
}

/// Host view of a checkpoint state for R4 filtering (members, activity, W, P_act).
#[derive(Clone)]
#[allow(dead_code)]
struct HView {
    epoch: u64,
    /// validator index → (pubkey, eb, act, exit, slashed) for members
    recs: HashMap<u64, ([u8; 48], u64, u64, u64, bool)>,
    p_act: u128,
    dep: u64,
    exit_btc: u64,
    cons: u64,
    /// σ(V): epoch of the view's state (header slot), V1.1.1 drift Δ_d
    state_epoch: u64,
}

fn hview(st: &State, epoch: u64) -> HView {
    let mut recs = HashMap::new();
    let mut p_act = 0u128;
    for (i, v) in members(st, epoch) {
        if v.activation_epoch == FAR_FUTURE_EPOCH {
            p_act += v.effective_balance as u128;
        }
        recs.insert(i, (v.pubkey, v.effective_balance, v.activation_epoch, v.exit_epoch, v.slashed));
    }
    HView { epoch, recs, p_act, dep: st.dep_btc, exit_btc: st.exit_btc, cons: st.cons_btc, state_epoch: st.header().slot / 32 }
}

/// R4: shortest leaf-ordered prefix of the filtered universe that meets §2.4; `None` if the universe does not.
#[allow(clippy::too_many_arguments)]
fn r4(ctx: &mut Ctx, hv: &HView, src: Cp, t: u64, root_t: [u8; 32], params: &Params, full: bool) -> Option<Vec<IndexedAtt>> {
    let zh = Zh::new();
    if t <= hv.epoch || t - hv.epoch > params.l_max as u64 {
        return None; // hard bound t − V.epoch ≤ L_max (§2.1.2 item 3)
    }
    let comm = load_committees(&ctx.raw, t);
    let fork = params.fork_at(t).ok()?.version;
    let domain = attester_domain(&fork, &params.gvr);
    let mut u: Vec<([u8; 32], IndexedAtt)> = Vec::new();
    let mut dropped_inactive = 0usize;
    let mut class1 = 0usize;
    for a in link_attestations(&ctx.raw, t, &comm) {
        if a.data.source != src || a.data.target != (t, root_t) || a.data.index != 0 || a.data.slot / 32 != t {
            continue;
        }
        if a.indices.is_empty() || a.indices.len() > 131072 {
            continue;
        }
        // V1.1-style classification of what a strict “active at t” rule would drop (class 1: in T(V) but inactive at
        // t; class 2: not in T(V)) — reporting only; V1.2 drops class 2 alone
        let c2 = a.indices.iter().any(|i| !hv.recs.contains_key(i));
        let c1 = !c2 && a.indices.iter().any(|i| hv.recs.get(i).is_some_and(|r| !(r.2 <= t && t < r.3)));
        if c1 {
            class1 += 1;
        }
        if c2 {
            dropped_inactive += 1;
            continue;
        }
        // individual signature validity (§2.5 item 3), blst
        let mut pks = Vec::with_capacity(a.indices.len());
        for i in &a.indices {
            let pk = hv.recs[i].0;
            let y = ctx.y(&pk);
            let mut xy = [0u8; 96];
            xy[..48].copy_from_slice(&pk);
            xy[0] &= 0x1f;
            xy[48..].copy_from_slice(&y);
            pks.push(blst::min_pk::PublicKey::deserialize(&xy).unwrap());
        }
        let refs: Vec<&blst::min_pk::PublicKey> = pks.iter().collect();
        let Ok(sig) = blst::min_pk::Signature::sig_validate(&a.sig, true) else { continue };
        let msg = signing_root(&a.data.root(&zh), &domain);
        if sig.fast_aggregate_verify(false, &msg, niumeta_eth_fin_r0_core::bls::DST, &refs) != blst::BLST_ERROR::BLST_SUCCESS {
            continue;
        }
        let leaf = a.leaf(&zh);
        if !u.iter().any(|(l, _)| *l == leaf) {
            u.push((leaf, a));
        }
    }
    u.sort_by(|x, y| x.0.cmp(&y.0));
    // threshold along the prefix
    let delta = t - hv.state_epoch; // V1.1.1 Δ_d
    let w: u128 = hv.recs.values().filter(|r| r.2 <= t && t < r.3).map(|r| r.1 as u128).sum();
    let (ae, bc) = churn_e(w);
    let d = delta as u128;
    let inflow = hv.dep as u128 + hv.p_act + d * (ae + (bc - ae));
    let outflow = hv.exit_btc as u128 + hv.cons as u128 + d * bc;
    if std::env::var_os("R4_DEBUG").is_some() {
        let mut seen = std::collections::HashSet::new();
        let mut su = 0u128;
        for (_, a) in &u {
            for i in &a.indices {
                if seen.insert(*i) && !hv.recs[i].4 && hv.recs[i].2 <= t && t < hv.recs[i].3 {
                    su += hv.recs[i].1 as u128;
                }
            }
        }
        eprintln!(
            "R4 universe {}→{t} view {} (age by state epoch {}): kept {} (class1 zero-weight {}) dropped(class2, not in T(V)) {} S/W(universe) {:.4}",
            src.0,
            hv.epoch,
            t - hv.state_epoch,
            u.len(),
            class1,
            dropped_inactive,
            su as f64 / w as f64
        );
    }
    let mut seen = std::collections::HashSet::new();
    let mut s = 0u128;
    for k in 0..u.len() {
        for i in &u[k].1.indices {
            if seen.insert(*i) && !hv.recs[i].4 && hv.recs[i].2 <= t && t < hv.recs[i].3 {
                s += hv.recs[i].1 as u128;
            }
        }
        if !full && threshold_holds(s, w, inflow, outflow, params.threshold_bps).unwrap_or(false) {
            return Some(u.into_iter().take(k + 1).map(|x| x.1).collect());
        }
    }
    if full && threshold_holds(s, w, inflow, outflow, params.threshold_bps).unwrap_or(false) {
        return Some(u.into_iter().map(|x| x.1).collect());
    }
    if std::env::var_os("R4_DEBUG").is_some() {
        eprintln!(
            "R4 debug {}→{t}: universe {} atts, S/W = {:.4}, need ≥ {:.4} (+drift)",
            src.0,
            u.len(),
            s as f64 / w as f64,
            params.threshold_bps as f64 / 1e4
        );
    }
    None
}

/// R3 search (V1.1.1): the lexicographically smallest target-epoch sequence K_1 < … < K_m = C1, K_{m+1} = C1 + 1
/// for which every step is feasible (`step(state, t)` returns the successor state iff the link to `t` can be proven
/// under the guest's rules). Depth-first, children in ascending epoch order, backtracking on dead ends.
pub fn lex_min_path<S, P>(start: S, c0: u64, c1: u64, step: &mut dyn FnMut(&S, u64) -> Option<(S, P)>) -> Option<Vec<P>> {
    fn rec<S, P>(s: S, last: u64, c1: u64, step: &mut dyn FnMut(&S, u64) -> Option<(S, P)>) -> Option<Vec<P>> {
        if last == c1 {
            return step(&s, c1 + 1).map(|(_, p)| vec![p]);
        }
        for t in last + 1..=c1 {
            if let Some((s2, p)) = step(&s, t) {
                if let Some(mut rest) = rec(s2, t, c1, step) {
                    rest.insert(0, p);
                    return Some(rest);
                }
            }
        }
        None
    }
    rec(start, c0, c1, step)
}

/// (S, W(t), dep, P_act, exit, cons) of a link's attestation list under a host view (same formulas as R4).
fn link_stats(hv: &HView, atts: &[IndexedAtt], t: u64) -> (u128, u128, u128, u128, u128, u128) {
    let w: u128 = hv.recs.values().filter(|r| r.2 <= t && t < r.3).map(|r| r.1 as u128).sum();
    let mut seen = std::collections::HashSet::new();
    let mut s = 0u128;
    for a in atts {
        for i in &a.indices {
            if seen.insert(*i) && !hv.recs[i].4 && hv.recs[i].2 <= t && t < hv.recs[i].3 {
                s += hv.recs[i].1 as u128;
            }
        }
    }
    (s, w, hv.dep as u128, hv.p_act, hv.exit_btc as u128, hv.cons as u128)
}

/// Build a witness by the V1.1 canonical rules. Returns (witness bytes, description).
pub fn build(b: &Build) -> (Vec<u8>, String) {
    let zh = Zh::new();
    let mut ctx = Ctx { zh: Zh::new(), raw: b.raw.clone(), states: HashMap::new(), chain: load_chain(&b.raw), ycache: HashMap::new() };
    let mut w = W::default();
    w.b(MAGIC);
    let mut params = b.params.clone();
    if b.mutation == Mut::ProfileG {
        params.forks.push(Fork { version: [7, 0, 0, 0], epoch: b.c0 + 1, profile: 2 });
    }
    put_params(&mut w, &params);
    let c0: Cp = (b.c0, ctx.root_at(b.c0));
    w.u64(if b.mutation == Mut::EpochHuge { 1u64 << 58 } else { c0.0 });
    w.b(&c0.1);
    // initial view
    let vi_e = b.v_init.unwrap_or(b.c0);
    let vi: Cp = (vi_e, ctx.root_at(vi_e));
    {
        let st = ctx.state(vi_e);
        assert_eq!(st.header().root(&zh), vi.1, "V_init state ↔ snapshot root");
    }
    let st = &ctx.states[&vi_e];
    let mem = members(st, vi_e);
    let pks: Vec<[u8; 48]> = mem.iter().map(|(_, v)| v.pubkey).collect();
    let y = ys(&pks);
    for (p, yy) in pks.iter().zip(y.iter()) {
        ctx.ycache.insert(*p, *yy);
    }
    let st = &ctx.states[&vi_e];
    let mut table: Option<Vec<[u8; 129]>> = None;
    if b.v_init.is_some() {
        w.u8(1);
        let ve = if b.mutation == Mut::VinitNotOlder { b.c0 } else { vi_e };
        w.u64(ve);
        if b.mutation == Mut::StateSlotMismatch {
            let mut raw = st.raw.clone();
            let sl = u64::from_le_bytes(raw[40..48].try_into().unwrap()) + 1;
            raw[40..48].copy_from_slice(&sl.to_le_bytes());
            let forged = State::load(raw, &zh);
            w.b(&forged.header().root(&zh));
            put_open(&mut w, &forged, &[], true, Mut::None, &zh);
        } else {
            w.b(&vi.1);
            put_open(&mut w, st, &[], true, Mut::None, &zh);
        }
        let mut recs: Vec<[u8; 129]> = mem.iter().zip(y.iter()).map(|((i, v), y)| host_rec(*i, v, y)).collect();
        match b.mutation {
            Mut::TableDropMember => {
                recs.remove(5);
            }
            Mut::TableDupRecord => {
                let r = recs[5];
                recs.insert(5, r);
            }
            Mut::TableStale => {
                let (si, sv) = (0..st.n).map(|i| (i, st.validator(i))).find(|(_, v)| v.exit_epoch <= vi_e).unwrap();
                let rec = host_rec(si, &sv, &[0u8; 48]);
                let pos = recs.iter().position(|r| u64::from_be_bytes(r[0..8].try_into().unwrap()) > si).unwrap();
                recs.insert(pos, rec);
            }
            Mut::TableEmpty => recs.clear(),
            _ => {}
        }
        table = Some(recs);
    } else {
        w.u8(0);
        put_open(&mut w, st, &[], true, Mut::None, &zh);
        let ymap: HashMap<u64, [u8; 48]> = mem.iter().map(|(i, _)| *i).zip(y.iter().copied()).collect();
        for i in 0..st.n {
            w.b(st.validator_raw(i));
            if let Some(y) = ymap.get(&i) {
                w.b(y);
            }
        }
    }
    // R3 (V1.1.1: lexicographically smallest feasible target sequence, DFS with backtracking) / R4 / §2.1.2
    let full = b.select == "full";
    #[derive(Clone)]
    struct St {
        phi: Phi,
        cur: Cp,
        hv: HView,
        j: usize,
        src: Cp,
    }
    struct Plan {
        t: u64,
        root: [u8; 32],
        dec: Option<Cp>,
        atts: Vec<IndexedAtt>,
        hv_t: HView,
    }
    let start = St { phi: Phi::new(vi, c0), cur: vi, hv: hview(&ctx.states[&vi_e], vi_e), j: 1, src: c0 };
    let l_max = params.l_max;
    let mut step = |st: &St, t: u64| -> Option<(St, Plan)> {
        let root_t = ctx.root_at(t);
        let dec = transfer_before_link(&st.phi, st.cur, st.hv.state_epoch, t);
        let _ = l_max; // the hard bound t − V.epoch ≤ L_max is checked by r4 (W window) below
        let hv_t = match dec {
            Some(vs) => {
                if !ctx.raw.join(format!("state_e{}.ssz", vs.0)).exists() {
                    eprintln!("R3: transfer target {} has no block post-state in the snapshot ⇒ infeasible", vs.0);
                    return None;
                }
                hview(ctx.state(vs.0), vs.0)
            }
            None => st.hv.clone(),
        };
        let atts = r4(&mut ctx, &hv_t, st.src, t, root_t, &b.params, full)?;
        let mut phi = st.phi.clone();
        phi.after_link(st.j, st.src, (t, root_t));
        let nst = St { phi, cur: dec.unwrap_or(st.cur), hv: hv_t.clone(), j: st.j + 1, src: (t, root_t) };
        Some((nst, Plan { t, root: root_t, dec, atts, hv_t }))
    };
    let plans = lex_min_path(start, b.c0, b.c1, &mut step).expect("R3: no feasible checkpoint sequence ⇒ job fails");
    let mut links = W::default();
    let mut phi = Phi::new(vi, c0);
    let mut cur = vi;
    let mut spine_last = c0;
    let mut ks: Vec<Cp> = vec![c0];
    let mut n_links = 0u32;
    let mut desc = String::new();
    let mut link_atts: Vec<Vec<IndexedAtt>> = Vec::new();
    let mut link1_ctx: Option<(HView, u64)> = None;
    let mut agg_pair: Option<(u64, u64)> = None;
    for (jj, pl) in plans.into_iter().enumerate() {
        let j = jj + 1;
        let src = ks[j - 1];
        let Plan { t, root: root_t, dec, mut atts, hv_t } = pl;
        // encode link: target, transfer, attestations
        links.u64(t);
        links.b(&root_t);
        let forced = dec.is_some();
        let flag = match b.mutation {
            Mut::TransferUnforced if j == 1 && !forced => true,
            Mut::TransferSkipped if forced => false,
            _ => forced,
        };
        if flag {
            links.u8(1);
            let vs = dec.unwrap_or(phi_latest_or(&phi, c0));
            let mut ancs = vec![cur];
            if vs.0 > c0.0 && spine_last != cur {
                ancs.push(spine_last);
            }
            ctx.state(vs.0);
            let sa = &ctx.states[&cur.0];
            let sb = &ctx.states[&vs.0];
            put_open(&mut links, sb, &ancs, true, b.mutation, &zh);
            put_diff(&mut links, sa, sb, vs.0, &zh, b.mutation);
            if forced {
                cur = vs;
                if vs.0 > c0.0 {
                    spine_last = vs;
                }
            }
        } else {
            links.u8(0);
        }
        if j == 1 && matches!(b.mutation, Mut::DriftEdgePass | Mut::DriftEdgeFail) {
            atts.pop();
            link1_ctx = Some((hv_t.clone(), t));
        }
        if j == 1 && b.mutation == Mut::AggInfinity {
            let a0 = atts[0].clone();
            let (x, y) = (a0.indices[0], a0.indices[1]);
            agg_pair = Some((x, y));
            atts.push(IndexedAtt { indices: vec![x, y], data: a0.data, sig: a0.sig });
            atts.sort_by_key(|a| a.leaf(&zh));
        }
        if j == 1 && b.mutation != Mut::None {
            let vst = &ctx.states[&cur.0];
            mutate_link(&mut atts, b.mutation, vst, cur.0);
            if !matches!(b.mutation, Mut::LeafOrder | Mut::DupAtt) {
                atts.sort_by_key(|a| a.leaf(&zh));
            }
        }
        let signers: usize = atts.iter().map(|a| a.indices.len()).sum();
        desc += &format!("link {j}: {}→{t} view {} transfer {} atts {} signer-slots {signers}\n", src.0, cur.0, forced, atts.len());
        links.u32(atts.len() as u32);
        for a in &atts {
            put_att(&mut links, a);
        }
        link_atts.push(atts.clone());
        phi.after_link(j, src, (t, root_t));
        ks.push((t, root_t));
        n_links += 1;
    }
    // table-level mutations that depend on the chosen attestations, then the table itself
    if let Some(mut recs) = table {
        let pos_of = |recs: &Vec<[u8; 129]>, i: u64| recs.iter().position(|r| u64::from_be_bytes(r[0..8].try_into().unwrap()) == i).unwrap();
        let signers: std::collections::HashSet<u64> = link_atts.iter().flatten().flat_map(|a| a.indices.iter().copied()).collect();
        match b.mutation {
            Mut::OffCurveSilent | Mut::OffCurveSigner => {
                let k = if b.mutation == Mut::OffCurveSigner {
                    pos_of(&recs, link_atts[0][0].indices[0])
                } else {
                    recs.iter().position(|r| !signers.contains(&u64::from_be_bytes(r[0..8].try_into().unwrap()))).unwrap()
                };
                // y + 1 (stays < p for these coordinates; off curve)
                let mut c = recs[k][103] as u16 + 1;
                let mut at = 103;
                loop {
                    recs[k][at] = c as u8;
                    if c < 256 {
                        break;
                    }
                    at -= 1;
                    c = recs[k][at] as u16 + 1;
                }
            }
            Mut::AggInfinity => {
                let (x, y) = agg_pair.unwrap();
                let (kx, ky) = (pos_of(&recs, x), pos_of(&recs, y));
                let mut neg = recs[kx];
                // −P_x = (x, p − y)
                let mut borrow = 0i32;
                for t in (0..48).rev() {
                    let d = niumeta_eth_fin_r0_core::g1acc::P_BE[t] as i32 - recs[kx][56 + t] as i32 - borrow;
                    neg[56 + t] = d.rem_euclid(256) as u8;
                    borrow = (d < 0) as i32;
                }
                recs[ky][8..104].copy_from_slice(&neg[8..104]);
            }
            Mut::DriftEdgePass | Mut::DriftEdgeFail => {
                let (hv1, t1) = link1_ctx.clone().unwrap();
                let l1 = &link_atts[0];
                let l2: std::collections::HashSet<u64> = link_atts[1].iter().flat_map(|a| a.indices.iter().copied()).collect();
                let s_idx = l1.iter().flat_map(|a| a.indices.iter().copied()).find(|i| l2.contains(i) && !hv1.recs[i].4).unwrap();
                let (s0, w0, dep, pact, exb, cons) = link_stats(&hv1, l1, t1);
                let delta = (t1 - hv1.state_epoch) as u128;
                let holds = |x: u128| {
                    let w = w0 + x;
                    let (ae, bc) = churn_e(w);
                    let inflow = dep + pact + delta * (ae + (bc - ae));
                    let outflow = exb + cons + delta * bc;
                    threshold_holds(s0 + x, w, inflow, outflow, b.params.threshold_bps).unwrap()
                };
                assert!(!holds(0), "prefix minus one must fail");
                let (mut lo, mut hi) = (0u128, 1u128 << 60);
                while hi - lo > 1 {
                    let mid = (lo + hi) / 2;
                    if holds(mid) {
                        hi = mid;
                    } else {
                        lo = mid;
                    }
                }
                assert!(holds(hi) && !holds(hi - 1));
                let x = if b.mutation == Mut::DriftEdgePass { hi } else { hi - 1 };
                let k = pos_of(&recs, s_idx);
                let eb = u64::from_be_bytes(recs[k][104..112].try_into().unwrap()) + x as u64;
                recs[k][104..112].copy_from_slice(&eb.to_be_bytes());
                eprintln!("drift edge: signer {s_idx} eb += {x} gwei (minimal passing = {hi})");
            }
            _ => {}
        }
        w.u64(recs.len() as u64);
        for r in &recs {
            w.b(r);
        }
    }
    w.u32(n_links);
    w.b(&links.0);
    // C1 opening + execution proof
    let c1: Cp = ks[ks.len() - 2];
    ctx.state(c1.0);
    let s1 = &ctx.states[&c1.0];
    assert_eq!(s1.header().root(&zh), c1.1, "C1 state ↔ snapshot root");
    put_open(&mut w, s1, &[spine_last], false, b.mutation, &zh);
    let bs = load_json(&b.raw.join(format!("bootstrap_0x{}.json", hex::encode(c1.1))));
    let ep = exec_from_bootstrap(&bs, &zh);
    assert_eq!(ep.body_root, s1.header().body_root);
    let sub = Tree::new(ep.leaves.clone(), 5, &zh);
    let node = |g: u64| -> [u8; 32] {
        match g {
            24 => ep.branch[0],
            13 => ep.branch[1],
            7 => ep.branch[2],
            2 => ep.branch[3],
            _ => {
                let d = depth_of(g);
                assert!(d >= 4 && g >> (d - 4) == 25);
                sub.node((1u64 << (d - 4)) | (g & ((1u64 << (d - 4)) - 1)), &zh)
            }
        }
    };
    w.b(&ep.state_root);
    w.u64(if b.mutation == Mut::ExecNumber { ep.block_number + 1 } else { ep.block_number });
    w.b(&ep.block_hash);
    let hs = helpers(&[body_g::EXEC_STATE_ROOT, body_g::EXEC_BLOCK_NUMBER, body_g::EXEC_BLOCK_HASH], node);
    w.u32(hs.len() as u32);
    for h in hs {
        w.b(&h);
    }
    (w.0, desc)
}

fn phi_latest_or(_phi: &Phi, c0: Cp) -> Cp {
    c0
}

fn mutate_link(atts: &mut Vec<IndexedAtt>, m: Mut, view: &State, view_e: u64) {
    match m {
        Mut::SigFlip => atts[0].sig[40] ^= 1,
        Mut::SigSwap => {
            let s = atts[0].sig;
            atts[0].sig = atts[1].sig;
            atts[1].sig = s;
        }
        Mut::DupAtt => {
            let a = atts[0].clone();
            atts.insert(1, a);
        }
        Mut::WrongSource => atts[0].data.source.1[0] ^= 1,
        Mut::SlotEpoch => atts[0].data.slot += 32,
        Mut::CommitteeIndex => atts[0].data.index = 1,
        Mut::InactiveSigner => {
            let (xi, _) = (0..view.n).map(|i| (i, view.validator(i))).find(|(_, v)| v.exit_epoch <= view_e).unwrap();
            let a = &mut atts[0];
            a.indices.push(xi);
            a.indices.sort_unstable();
        }
        Mut::DropSigner => {
            let a = atts.iter_mut().find(|a| a.indices.len() >= 2).unwrap();
            a.indices.remove(0);
        }
        Mut::LeafOrder => atts.swap(0, 1),
        Mut::BelowThreshold => {
            atts.pop();
        }
        _ => {}
    }
}

#[cfg(test)]
mod tests {
    use super::lex_min_path;

    #[test]
    fn r3_backtracks_on_late_justification() {
        // C0 = 10, C1 = 13. 10→11 is provable but 11 is a dead end (no link has source 11);
        // 10→12→13→14 is feasible. Greedy-earliest would loop on 11; lexicographic DFS returns [12, 13, 14].
        let ok = |s: u64, t: u64| matches!((s, t), (10, 11) | (10, 12) | (12, 13) | (13, 14) | (10, 13));
        let mut step = |s: &u64, t: u64| if ok(*s, t) { Some((t, t)) } else { None };
        assert_eq!(lex_min_path(10u64, 10, 13, &mut step), Some(vec![12, 13, 14]));
        // all feasible ⇒ consecutive epochs
        let mut all = |_s: &u64, t: u64| Some((t, t));
        assert_eq!(lex_min_path(10u64, 10, 13, &mut all), Some(vec![11, 12, 13, 14]));
        // no feasible ⇒ None
        let mut none = |s: &u64, t: u64| if *s == 10 && t == 11 { Some((t, t)) } else { None };
        assert_eq!(lex_min_path(10u64, 10, 13, &mut none), None);
    }
}

/// V1.1-drop classification (P3-B V1.2 §11.5 item 6): for target `t` (source = the snapshot checkpoint of `t − 1`)
/// under view `v`, every on-chain aggregate with matching source / target is classified as kept-as-is, class 1
/// (all signers in T(V) but some inactive at t — dropped by V1.1, zero-weight under V1.2) or class 2 (some signer not
/// in T(V) — dropped under both). Returns (age by state epoch, n_ok, n_class1, n_class2, S/W strict V1.1, S/W V1.2).
pub fn classify(raw: &Path, v: u64, t: u64) -> (u64, usize, usize, usize, f64, f64) {
    let mut ctx = Ctx { zh: Zh::new(), raw: raw.to_path_buf(), states: HashMap::new(), chain: load_chain(raw), ycache: HashMap::new() };
    let hv = hview(ctx.state(v), v);
    let src = (t - 1, ctx.root_at(t - 1));
    let root_t = ctx.root_at(t);
    let comm = load_committees(raw, t);
    let w: u128 = hv.recs.values().filter(|r| r.2 <= t && t < r.3).map(|r| r.1 as u128).sum();
    let (mut ok, mut c1, mut c2) = (0, 0, 0);
    let (mut s11, mut s12) = (std::collections::HashSet::new(), std::collections::HashSet::new());
    let mut seen = std::collections::HashSet::new();
    for a in link_attestations(raw, t, &comm) {
        if a.data.source != src || a.data.target != (t, root_t) {
            continue;
        }
        if !seen.insert(a.leaf(&ctx.zh)) {
            continue;
        }
        let not_member = a.indices.iter().any(|i| !hv.recs.contains_key(i));
        let inactive = a.indices.iter().any(|i| hv.recs.get(i).is_some_and(|r| !(r.2 <= t && t < r.3)));
        if not_member {
            c2 += 1;
            continue;
        }
        if inactive {
            c1 += 1;
        } else {
            ok += 1;
            s11.extend(a.indices.iter().copied());
        }
        s12.extend(a.indices.iter().copied());
    }
    let sum = |set: &std::collections::HashSet<u64>| -> u128 {
        set.iter().filter_map(|i| hv.recs.get(i)).filter(|r| !r.4 && r.2 <= t && t < r.3).map(|r| r.1 as u128).sum()
    };
    (t - hv.state_epoch, ok, c1, c2, sum(&s11) as f64 / w as f64, sum(&s12) as f64 / w as f64)
}
