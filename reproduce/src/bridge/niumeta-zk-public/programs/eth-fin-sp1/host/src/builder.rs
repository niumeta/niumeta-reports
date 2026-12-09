//! UNTRUSTED witness builder from raw beacon data (checkpoint-sync SSZ states + beacon-API JSON).
//! Every value it produces is re-verified by the guest; the builder self-checks roots so that a data-source
//! problem is reported here rather than as a guest rejection.

use crate::model::*;
use crate::state::{le64, parse_state, State};
use eth_fin_sp1_core::sha::hash2;
use eth_fin_sp1_core::ssz::{self, Header, Validator, Zh, H, Z};
use eth_fin_sp1_core::table::{is_member, Rec, Registry};
use serde_json::Value;
use std::collections::{BTreeMap, HashMap};
use std::path::{Path, PathBuf};

pub const MAINNET_GVR: &str = "4b363db94e286120d76eb905340fdd4e54bfe9f06bf33ff6cf5ad27f511bfe95";
pub const FULU_EPOCH: u64 = 411_392;

pub fn mainnet_params() -> ParamsM {
    ParamsM {
        gvr: hx32(MAINNET_GVR),
        t_bps: 8500,
        l_max: 64,
        forks: vec![([5, 0, 0, 0], 364_032, 1), ([6, 0, 0, 0], FULU_EPOCH, 1)],
    }
}

pub fn hx(s: &str) -> Vec<u8> {
    hex::decode(s.trim_start_matches("0x")).unwrap()
}
pub fn hx32(s: &str) -> H {
    hx(s).try_into().unwrap()
}
fn num(v: &Value) -> u64 {
    v.as_str().unwrap().parse().unwrap()
}

pub struct Cp {
    pub epoch: u64,
    pub root: H,
    pub header: Header,
    pub boot: Value,
}

pub fn load_cp(aux: &Path, e: u64) -> Cp {
    let v: Value = serde_json::from_slice(&std::fs::read(aux.join(format!("cp_{e}.json"))).unwrap()).unwrap();
    let h = &v["header"];
    Cp {
        epoch: e,
        root: hx32(v["root"].as_str().unwrap()),
        header: Header {
            slot: num(&h["slot"]),
            proposer_index: num(&h["proposer_index"]),
            parent_root: hx32(h["parent_root"].as_str().unwrap()),
            state_root: hx32(h["state_root"].as_str().unwrap()),
            body_root: hx32(h["body_root"].as_str().unwrap()),
        },
        boot: v["bootstrap"].clone(),
    }
}

pub fn load_state(raw_dir: &Path, cp: &Cp, zh: &Zh) -> State {
    let raw = std::fs::read(raw_dir.join(format!("state_e{}.ssz", cp.epoch))).unwrap();
    let st = parse_state(raw, cp.header.slot / 32 >= FULU_EPOCH, zh);
    assert_eq!(st.root(), cp.header.state_root, "state SSZ root != header.state_root (epoch {})", cp.epoch);
    assert_eq!(ssz::htr_header(&cp.header, zh), cp.root);
    st
}

pub fn open_of(st: &State, cp: &Cp) -> OpenM {
    OpenM { header: cp.header, fields: st.fields, fork: st.fork }
}

/// Uncompressed coordinates of a registry pubkey (host decompression; the guest re-checks everything).
pub fn coords(pk: &[u8; 48]) -> [u8; 96] {
    sp1_bls12_381::G1Affine::from_compressed(pk).unwrap().to_uncompressed()
}

/// Member coordinates for a state, multi-threaded, cached by validator index.
pub fn member_coords(st: &State, epoch: u64, cache: &mut HashMap<u64, [u8; 96]>) {
    let todo: Vec<u64> = (0..st.n())
        .filter(|&i| {
            let v = Validator::new(st.validator(i)).unwrap();
            is_member(v.exit_epoch(), epoch) && !cache.contains_key(&i)
        })
        .collect();
    let nt = 8;
    let chunk = todo.len().div_ceil(nt).max(1);
    let res: Vec<Vec<(u64, [u8; 96])>> = std::thread::scope(|s| {
        let hs: Vec<_> = todo
            .chunks(chunk)
            .map(|c| {
                s.spawn(move || {
                    c.iter()
                        .map(|&i| (i, coords(Validator::new(st.validator(i)).unwrap().pubkey())))
                        .collect::<Vec<_>>()
                })
            })
            .collect();
        hs.into_iter().map(|h| h.join().unwrap()).collect()
    });
    for v in res {
        cache.extend(v);
    }
}

pub fn table_recs(st: &State, epoch: u64, cache: &HashMap<u64, [u8; 96]>) -> Vec<Rec> {
    (0..st.n())
        .filter_map(|i| {
            let v = Validator::new(st.validator(i)).unwrap();
            is_member(v.exit_epoch(), epoch).then(|| {
                Rec::from_validator(i, &v, eth_fin_sp1_core::bls::raw_from_be(&cache[&i]))
            })
        })
        .collect()
}

// ───────────────────────── attestations ─────────────────────────

pub struct Committees(HashMap<(u64, u64), Vec<u64>>);

pub fn load_committees(aux: &Path, e: u64) -> Committees {
    let v: Value = serde_json::from_slice(&std::fs::read(aux.join(format!("committees_{e}.json"))).unwrap()).unwrap();
    let mut m = HashMap::new();
    for c in v["data"].as_array().unwrap() {
        m.insert((num(&c["slot"]), num(&c["index"])), c["validators"].as_array().unwrap().iter().map(num).collect());
    }
    Committees(m)
}

fn bit(b: &[u8], i: usize) -> bool {
    b[i / 8] >> (i % 8) & 1 == 1
}

pub fn att_data_bytes(d: &Value) -> [u8; 128] {
    let mut o = [0u8; 128];
    o[0..8].copy_from_slice(&num(&d["slot"]).to_le_bytes());
    o[8..16].copy_from_slice(&num(&d["index"]).to_le_bytes());
    o[16..48].copy_from_slice(&hx(d["beacon_block_root"].as_str().unwrap()));
    o[48..56].copy_from_slice(&num(&d["source"]["epoch"]).to_le_bytes());
    o[56..88].copy_from_slice(&hx(d["source"]["root"].as_str().unwrap()));
    o[88..96].copy_from_slice(&num(&d["target"]["epoch"]).to_le_bytes());
    o[96..128].copy_from_slice(&hx(d["target"]["root"].as_str().unwrap()));
    o
}

/// Electra `get_attesting_indices` (committee_bits ascending, aggregation_bits concatenated), sorted.
pub fn indexed(a: &Value, com: &BTreeMap<u64, Committees>) -> AttM {
    let data = att_data_bytes(&a["data"]);
    let slot = le64(&data[0..8]);
    let agg = hx(a["aggregation_bits"].as_str().unwrap());
    let cb = hx(a["committee_bits"].as_str().unwrap());
    let cm = &com[&(slot / 32)].0;
    let mut off = 0usize;
    let mut idx = Vec::new();
    for ci in 0..64u64 {
        if !bit(&cb, ci as usize) {
            continue;
        }
        let members = &cm[&(slot, ci)];
        for (k, v) in members.iter().enumerate() {
            if bit(&agg, off + k) {
                idx.push(*v);
            }
        }
        off += members.len();
    }
    idx.sort_unstable();
    idx.dedup();
    AttM { idx, data, sig: hx(a["signature"].as_str().unwrap()).try_into().unwrap() }
}

pub fn att_leaf(a: &AttM, zh: &Zh) -> H {
    let ib: Vec<u8> = a.idx.iter().flat_map(|i| i.to_le_bytes()).collect();
    let dr = ssz::AttData { raw: &a.data }.htr(zh);
    ssz::htr_indexed_attestation(&ib, a.idx.len() as u64, &dr, &a.sig, zh).unwrap()
}

/// All on-chain attestations with data.source == src and data.target == tgt (included in epochs t and t+1),
/// deduplicated by leaf and sorted by leaf.
pub fn link_atts(aux: &Path, src: (u64, H), tgt: (u64, H), com: &BTreeMap<u64, Committees>, zh: &Zh) -> Vec<AttM> {
    let mut out: BTreeMap<H, AttM> = BTreeMap::new();
    for s in tgt.0 * 32..(tgt.0 + 2) * 32 {
        let p = aux.join(format!("blocks/{s}.json"));
        let Ok(b) = std::fs::read(&p) else { continue };
        let v: Value = serde_json::from_slice(&b).unwrap();
        let Some(atts) = v["data"]["message"]["body"]["attestations"].as_array() else { continue };
        for a in atts {
            let d = &a["data"];
            if num(&d["source"]["epoch"]) != src.0
                || hx32(d["source"]["root"].as_str().unwrap()) != src.1
                || num(&d["target"]["epoch"]) != tgt.0
                || hx32(d["target"]["root"].as_str().unwrap()) != tgt.1
            {
                continue;
            }
            let m = indexed(a, com);
            out.insert(att_leaf(&m, zh), m);
        }
    }
    out.into_values().collect()
}

// ───────────────────────── registry diff ─────────────────────────

/// Layers of the depth-40 validators data tree of `st` (layer 0 = leaves), padded with zero hashes.
pub fn reg_layers(st: &State, zh: &Zh) -> Vec<Vec<H>> {
    layers_from_leaves((0..st.n()).map(|i| Validator::new(st.validator(i)).unwrap().htr()).collect(), zh)
}

pub fn layers_from_leaves(leaves: Vec<H>, zh: &Zh) -> Vec<Vec<H>> {
    let mut layers = vec![leaves];
    for l in 0..40usize {
        let cur = &layers[l];
        let nx: Vec<H> =
            (0..cur.len().div_ceil(2)).map(|i| hash2(&cur[2 * i], cur.get(2 * i + 1).unwrap_or(&zh.0[l]))).collect();
        layers.push(nx);
    }
    layers
}

fn node(layers: &[Vec<H>], zh: &Zh, l: usize, p: u64) -> H {
    layers[l].get(p as usize).copied().unwrap_or(zh.0[l])
}

/// Helpers in the guest's consumption order (consensus-specs `get_helper_indices`, descending gindex).
pub fn helpers(pos: &[u64], layers: &[Vec<H>], zh: &Zh) -> Vec<H> {
    let mut nodes = pos.to_vec();
    let mut out = Vec::new();
    for l in 0..40usize {
        let mut next = Vec::new();
        let mut i = nodes.len();
        while i > 0 {
            i -= 1;
            let p = nodes[i];
            if p & 1 == 1 {
                if i > 0 && nodes[i - 1] == p - 1 {
                    i -= 1;
                } else {
                    out.push(node(layers, zh, l, p - 1));
                }
            } else {
                out.push(node(layers, zh, l, p + 1));
            }
            next.push(p >> 1);
        }
        next.reverse();
        nodes = next;
    }
    out
}

pub fn diff_ops(a: &State, b: &State, eb_epoch: u64, cache: &HashMap<u64, [u8; 96]>) -> Vec<OpM> {
    let mut ops = Vec::new();
    for i in 0..b.n() {
        let nb: [u8; 121] = b.validator(i).try_into().unwrap();
        if i < a.n() {
            let oa: [u8; 121] = a.validator(i).try_into().unwrap();
            if oa != nb {
                ops.push(OpM { i, old: Some(oa), new: nb, xy: None });
            }
        } else {
            let v = Validator::new(&nb).unwrap();
            let xy = is_member(v.exit_epoch(), eb_epoch).then(|| cache.get(&i).copied().unwrap_or_else(|| coords(v.pubkey())));
            ops.push(OpM { i, old: None, new: nb, xy });
        }
    }
    ops
}

// ───────────────────────── execution payload (C1) ─────────────────────────

fn u256_le(s: &str) -> H {
    let v: u128 = s.parse().unwrap();
    let mut o = Z;
    o[..16].copy_from_slice(&v.to_le_bytes());
    o
}

/// ExecutionPayload field chunks from the LC bootstrap's execution header, plus the body branch (gindex 25).
pub fn exec_fields(cp: &Cp, zh: &Zh) -> (Vec<H>, Vec<H>) {
    let e = &cp.boot["data"]["header"]["execution"];
    let h = |k: &str| hx32(e[k].as_str().unwrap());
    let extra = hx(e["extra_data"].as_str().unwrap());
    let mut f = vec![
        h("parent_hash"),
        ssz::chunk_bytes(&hx(e["fee_recipient"].as_str().unwrap())),
        h("state_root"),
        h("receipts_root"),
        ssz::merkleize_bytes(&hx(e["logs_bloom"].as_str().unwrap()), 3, zh).unwrap(),
        h("prev_randao"),
        ssz::chunk_u64(num(&e["block_number"])),
        ssz::chunk_u64(num(&e["gas_limit"])),
        ssz::chunk_u64(num(&e["gas_used"])),
        ssz::chunk_u64(num(&e["timestamp"])),
        ssz::mix_len(&ssz::merkleize_bytes(&extra, 0, zh).unwrap(), extra.len() as u64),
        u256_le(e["base_fee_per_gas"].as_str().unwrap()),
        h("block_hash"),
        h("transactions_root"),
        h("withdrawals_root"),
        ssz::chunk_u64(num(&e["blob_gas_used"])),
        ssz::chunk_u64(num(&e["excess_blob_gas"])),
    ];
    f.resize(32, Z);
    let br: Vec<H> =
        cp.boot["data"]["header"]["execution_branch"].as_array().unwrap().iter().map(|x| hx32(x.as_str().unwrap())).collect();
    let mut t = f.clone();
    let root = ssz::merkle_pow2(&mut t);
    assert_eq!(ssz::branch_root(&root, 9, &br), cp.header.body_root, "execution branch does not open to body_root");
    (f, br)
}

// ───────────────────────── assembler (P3-B V1.1 §5.4 / §5.5) ─────────────────────────

pub fn lmax_params(l_max: u16) -> ParamsM {
    ParamsM { l_max, ..mainnet_params() }
}

/// The core `Params` for a model (parsed through the guest's own reader).
pub fn core_params(p: &ParamsM) -> eth_fin_sp1_core::params::Params {
    let mut b = Vec::new();
    b.extend_from_slice(&p.gvr);
    b.extend_from_slice(&p.t_bps.to_le_bytes());
    b.extend_from_slice(&p.l_max.to_le_bytes());
    b.push(p.forks.len() as u8);
    for (v, e, pr) in &p.forks {
        b.extend_from_slice(v);
        b.extend_from_slice(&e.to_le_bytes());
        b.push(*pr);
    }
    eth_fin_sp1_core::params::Params::read(&mut eth_fin_sp1_core::wire::Rd::new(&b)).unwrap()
}

#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum Mode {
    Rebind,
    /// table mode with V_init.epoch (the previous proof's last view; its table is recomputed from the snapshot)
    Table(u64),
}

pub struct Job {
    pub aux: PathBuf,
    pub raw: PathBuf,
    pub params: ParamsM,
    pub mode: Mode,
    pub c0: u64,
    pub c1: u64,
}

pub struct Built {
    pub wit: WitM,
    /// host recomputation of A(V_init) (expected `prev_registry_accumulator` in table mode)
    pub a_init: H,
    /// host recomputation (rebuild from the snapshot state) of A(last view) — §4.3 item 6
    pub a_last: H,
    pub last_view: u64,
    pub transitions: Vec<(u64, u64)>,
}

/// A view held by the assembler: snapshot state + canonical member table (rebuilt from the state).
pub struct ViewH {
    pub cp: Cp,
    pub st: State,
    pub reg: Registry,
}

pub fn make_view(aux: &Path, raw: &Path, e: u64, cache: &mut HashMap<u64, [u8; 96]>, zh: &Zh) -> ViewH {
    let cp = load_cp(aux, e);
    let st = load_state(raw, &cp, zh);
    member_coords(&st, e, cache);
    let recs = table_recs(&st, e, cache);
    let reg = Registry::from_parts(e, cp.root, st.n(), st.fields[11], recs).unwrap();
    ViewH { cp, st, reg }
}

fn vm(st: &State) -> ViewM {
    ViewM { rho: st.rho, n: st.n() }
}

/// R4: drop attestations failing §2.5 checks 1–3 under the view, sort by leaf, shortest prefix meeting §2.4.
pub fn shortest_prefix(u: Vec<AttM>, v: &ViewH, p: &eth_fin_sp1_core::params::Params, t: u64, zh: &Zh) -> Option<Vec<AttM>> {
    use eth_fin_sp1_core::bls;
    let reg = &v.reg;
    let pos = reg.positions();
    let domain = eth_fin_sp1_core::link::attester_domain(p, t).ok()?;
    let mut ok: Vec<(H, AttM)> = Vec::new();
    let mut drop = [0usize; 5]; // data, order, not-in-T, inactive, sig
    let nu = u.len();
    'att: for a in u {
        let d = ssz::AttData { raw: &a.data };
        if d.slot() / 32 != t || d.index() != 0 || a.idx.is_empty() || a.idx.len() > ssz::ELECTRA_MAX_INDICES {
            drop[0] += 1;
            continue;
        }
        let mut agg = bls::Agg::new();
        for w in a.idx.windows(2) {
            if w[0] >= w[1] {
                drop[1] += 1;
                continue 'att;
            }
        }
        for &i in &a.idx {
            if i >= reg.n || pos[i as usize] == u32::MAX {
                drop[2] += 1;
                continue 'att;
            }
            let r = &reg.recs[pos[i as usize] as usize];
            agg.add(&r.pk); // V1.2: inactive table members are zero-weight participants
        }
        let (Some(apk), Ok(sig)) = (agg.finish(), bls::decode_sig(&a.sig)) else { continue };
        let m = hash2(&d.htr(zh), &domain);
        if !bls::verify_one(&apk, &m, &sig) {
            drop[4] += 1;
            continue;
        }
        ok.push((att_leaf(&a, zh), a));
    }
    ok.sort_by(|x, y| x.0.cmp(&y.0));
    if drop.iter().sum::<usize>() > 0 {
        eprintln!("[asm] R4 t={t} view={}: {} of {nu} eligible; dropped data/order/not-in-T/inactive/sig = {drop:?}", reg.epoch, ok.len());
    }
    let delta = t - reg.epoch;
    let w = reg.w_window(p.l_max)[delta as usize];
    let delta_d = t - v.cp.header.slot / 32; // V1.1.1: drift Δ_d = t − σ(V)
    let dep = le64(&v.st.fields[29]);
    let ex = le64(&v.st.fields[30]);
    let cons = le64(&v.st.fields[32]);
    let (inflow, outflow) = eth_fin_sp1_core::link::drift(dep, ex, cons, reg.p_act(), w, delta_d).ok()?;
    let mut seen = vec![0u64; (reg.n as usize).div_ceil(64)];
    let mut s: u128 = 0;
    for (k, (_, a)) in ok.iter().enumerate() {
        for &i in &a.idx {
            let (wi, bi) = ((i / 64) as usize, i % 64);
            if seen[wi] >> bi & 1 == 0 {
                seen[wi] |= 1 << bi;
                let r = &reg.recs[pos[i as usize] as usize];
                if !r.slashed && r.act <= t && t < r.exit {
                    s += r.eb as u128;
                }
            }
        }
        if w > 0 && eth_fin_sp1_core::link::threshold_holds(s, w, inflow, outflow, p.threshold_bps) {
            return Some(ok.into_iter().take(k + 1).map(|x| x.1).collect());
        }
    }
    None
}

fn branch_for(stb: &State, a_epoch: u64) -> Vec<H> {
    stb.block_roots_branch((a_epoch * 32 % 8192) as usize)
}

/// seg(a, b) on the snapshot (§2.1.4 V1.1.1) — used by the assembler's feasibility test.
fn seg_ok(a: (u64, H), b_root: &H, b_slot: u64, stb: &State) -> bool {
    if a.1 == *b_root {
        return true;
    }
    let sa = a.0 * 32;
    sa < b_slot && b_slot <= sa + 8192 && stb.block_root_at((sa % 8192) as usize) == a.1
}

/// R3 (V1.1.1): lexicographically smallest feasible target-epoch sequence, DFS with epochs ascending and
/// backtracking. `step(state, head, t, is_final)` returns the successor state and payload when the link
/// head → t is provable under the guest rules (None = dead). Targets ≤ C1.epoch until C1 is hit; then C1 + 1.
pub fn lex_min_path<S, X>(
    c0: u64,
    c1: u64,
    init: &S,
    step: &mut dyn FnMut(&S, u64, u64, bool) -> Option<(S, X)>,
) -> Option<Vec<(u64, X)>> {
    fn go<S, X>(head: u64, c1: u64, st: &S, step: &mut dyn FnMut(&S, u64, u64, bool) -> Option<(S, X)>) -> Option<Vec<(u64, X)>> {
        if head == c1 {
            let (_, x) = step(st, head, c1 + 1, true)?;
            return Some(vec![(c1 + 1, x)]);
        }
        for t in head + 1..=c1 {
            if let Some((s2, x)) = step(st, head, t, false) {
                if let Some(mut rest) = go(t, c1, &s2, step) {
                    rest.insert(0, (t, x));
                    return Some(rest);
                }
            }
        }
        None
    }
    go(c0, c1, init, step)
}

#[derive(Clone)]
struct DfsState {
    view_e: u64,
    phi: Vec<(u64, H)>,
    spine_prev: (u64, H),
    head_root: H,
    j: u32,
}

struct PlanLink {
    tgt: (u64, H),
    switch_to: Option<(u64, H)>,
    atts: Vec<AttM>,
}

pub fn build(job: &Job) -> Built {
    use eth_fin_sp1_core::verify::{view_rule, ViewStep};
    let zh = Zh::new();
    let p = core_params(&job.params);
    let mut cache: HashMap<u64, [u8; 96]> = HashMap::new();
    let mut views: HashMap<u64, ViewH> = HashMap::new();
    let cp0 = load_cp(&job.aux, job.c0);
    let c0 = (job.c0, cp0.root);
    let v_init_e = match job.mode {
        Mode::Rebind => job.c0,
        Mode::Table(e) => e,
    };
    views.insert(v_init_e, make_view(&job.aux, &job.raw, v_init_e, &mut cache, &zh));
    let v_init = (v_init_e, views[&v_init_e].cp.root);
    eprintln!("[asm] V_init {} n = {} |T| = {}", v_init_e, views[&v_init_e].reg.n, views[&v_init_e].reg.recs.len());
    let cp1 = load_cp(&job.aux, job.c1);
    let st1 = load_state(&job.raw, &cp1, &zh);
    let mut com: BTreeMap<u64, Committees> = BTreeMap::new();
    let init = DfsState {
        view_e: v_init_e,
        phi: if v_init != c0 { vec![v_init, c0] } else { vec![v_init] },
        spine_prev: c0,
        head_root: c0.1,
        j: 0,
    };
    let mut step = |st: &DfsState, head: u64, t: u64, is_final: bool| -> Option<(DfsState, PlanLink)> {
        let cpt = load_cp(&job.aux, t);
        let tgt = (t, cpt.root);
        let src = (head, st.head_root);
        let mut ns = st.clone();
        ns.j += 1;
        let sigma = views[&st.view_e].cp.header.slot / 32;
        let switch_to = match view_rule(st.view_e, sigma, t, &st.phi) {
            ViewStep::Keep => None,
            ViewStep::SwitchTo(vb) => {
                if !views.contains_key(&vb.0) {
                    views.insert(vb.0, make_view(&job.aux, &job.raw, vb.0, &mut cache, &zh));
                }
                let vbh = &views[&vb.0];
                let va = (st.view_e, views[&st.view_e].cp.root);
                if !seg_ok(va, &vb.1, vbh.cp.header.slot, &vbh.st) {
                    return None;
                }
                if vb.0 > c0.0 {
                    if st.spine_prev != va && !seg_ok(st.spine_prev, &vb.1, vbh.cp.header.slot, &vbh.st) {
                        return None;
                    }
                    ns.spine_prev = vb;
                }
                ns.view_e = vb.0;
                Some(vb)
            }
        };
        if t - ns.view_e > p.l_max as u64 {
            return None; // §2.1.2 item 3: hard bound
        }
        com.entry(t).or_insert_with(|| load_committees(&job.aux, t));
        let u = link_atts(&job.aux, src, tgt, &com, &zh);
        let nu = u.len();
        let atts = shortest_prefix(u, &views[&ns.view_e], &p, t, &zh)?;
        if is_final && !seg_ok(ns.spine_prev, &cp1.root, cp1.header.slot, &st1) {
            return None;
        }
        eprintln!("[asm] link {} -> {}: prefix {} of {} (view {})", head, t, atts.len(), nu, ns.view_e);
        if ns.j >= 2 && t == head + 1 && !ns.phi.contains(&src) {
            ns.phi.push(src);
        }
        ns.head_root = tgt.1;
        Some((ns, PlanLink { tgt, switch_to, atts }))
    };
    let plan = lex_min_path(job.c0, job.c1, &init, &mut step).expect("R3: no feasible checkpoint sequence (job fails)");
    drop(step);
    // materialize the transitions along the chosen path
    let view0 = open_of(&views[&v_init_e].st, &views[&v_init_e].cp);
    let view0_v = vm(&views[&v_init_e].st);
    let a_init = views[&v_init_e].reg.acc.unwrap();
    let reg = match job.mode {
        Mode::Table(_) => RegM::Table { recs: views[&v_init_e].reg.recs.iter().map(|r| r.to_bytes()).collect() },
        Mode::Rebind => RegM::Rebind {
            vals: views[&v_init_e].st.validators().to_vec(),
            coords: views[&v_init_e].reg.recs.iter().map(|r| cache[&r.index]).collect(),
        },
    };
    let mut cur = v_init_e;
    let mut spine_prev = c0;
    let mut links = Vec::new();
    let mut transitions = Vec::new();
    for (_, pl) in plan {
        let mut trans = None;
        if let Some(vb) = pl.switch_to {
            let (va_v, vb_v) = (&views[&cur], &views[&vb.0]);
            let va = (cur, va_v.cp.root);
            let mut branches = Vec::new();
            if va.1 != vb.1 {
                branches.push(branch_for(&vb_v.st, va.0));
            }
            if vb.0 > c0.0 {
                if spine_prev != va && spine_prev.1 != vb.1 {
                    branches.push(branch_for(&vb_v.st, spine_prev.0));
                }
                spine_prev = vb;
            }
            let ops = diff_ops(&va_v.st, &vb_v.st, vb.0, &cache);
            let pos: Vec<u64> = ops.iter().map(|o| o.i).collect();
            let hl = if pos.is_empty() { vec![] } else { helpers(&pos, &reg_layers(&vb_v.st, &zh), &zh) };
            eprintln!("[asm] transition {} -> {}: {} opened, {} helpers", va.0, vb.0, ops.len(), hl.len());
            transitions.push((va.0, vb.0));
            trans = Some(TransM { open: open_of(&vb_v.st, &vb_v.cp), view: vm(&vb_v.st), branches, ops, helpers: hl });
            cur = vb.0;
        }
        links.push(LinkM { tgt: pl.tgt, trans, atts: pl.atts });
    }
    let c1_branch = if spine_prev.1 == cp1.root { vec![] } else { branch_for(&st1, spine_prev.0) };
    let (payload_fields, body_branch) = exec_fields(&cp1, &zh);
    let wit = WitM {
        params: job.params.clone(),
        c0,
        v_init: matches!(job.mode, Mode::Table(_)).then_some(v_init),
        view0,
        view0_v,
        reg,
        links,
        c1_open: open_of(&st1, &cp1),
        c1_branch,
        payload_fields,
        body_branch,
    };
    Built { wit, a_init, a_last: views[&cur].reg.acc.unwrap(), last_view: cur, transitions }
}

/// Diagnostic (batch 2): provability of links (t−1 → t) under a fixed view, as the view ages.
pub fn lagscan(aux: &Path, raw: &Path, view_e: u64, t_from: u64, t_to: u64) {
    let zh = Zh::new();
    let p = core_params(&ParamsM { l_max: 1024, ..mainnet_params() });
    let mut cache = HashMap::new();
    let v = make_view(aux, raw, view_e, &mut cache, &zh);
    let mut com: BTreeMap<u64, Committees> = BTreeMap::new();
    for t in t_from..=t_to {
        let (Ok(_), Ok(_)) = (std::fs::metadata(aux.join(format!("cp_{t}.json"))), std::fs::metadata(aux.join(format!("cp_{}.json", t - 1)))) else { continue };
        com.insert(t, load_committees(aux, t));
        let src = (t - 1, load_cp(aux, t - 1).root);
        let tgt = (t, load_cp(aux, t).root);
        let u = link_atts(aux, src, tgt, &com, &zh);
        let r = shortest_prefix(u, &v, &p, t, &zh);
        println!("lagscan view={view_e} t={t} Δ={} provable={}", t - view_e, r.map_or("NO".to_string(), |a| format!("yes ({} atts)", a.len())));
    }
}
