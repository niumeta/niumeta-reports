//! Native unit / synthetic end-to-end tests of the guest logic (core runs natively; same code as in the zkVM).

use crate::builder::{helpers, layers_from_leaves};
use crate::model::*;
use eth_fin_sp1_core::link::{churn_e, threshold_holds};
use eth_fin_sp1_core::sha::{hash2, sha256, Sha256};
use eth_fin_sp1_core::ssz::{self, Header, Validator, Zh, H, Z};
use eth_fin_sp1_core::table::{self, is_member, Rec};
use eth_fin_sp1_core::pv::PV_LEN;
use eth_fin_sp1_core::Error;
use sp1_bls12_381::hash_to_curve::{ExpandMsgXmd, HashToCurve};
use sp1_bls12_381::{G1Affine, G1Projective, G2Affine, G2Projective, Scalar};

/// The guest verifier with the volunteer (all-zero) recipient; the recipient never affects accept / reject or the
/// 402 B prefix (REIMB-R2 tests at the end of this file).
fn verify(w: &[u8]) -> Result<[u8; PV_LEN], Error> {
    eth_fin_sp1_core::verify(w, &crate::VOLUNTEER)
}

const FAR: u64 = u64::MAX;
const ETH: u64 = 1_000_000_000;

// ───────────── primitives ─────────────

#[test]
fn sha_matches_reference() {
    use sha2::Digest;
    for len in [0usize, 1, 55, 56, 63, 64, 65, 119, 120, 128, 1000, 4097] {
        let d: Vec<u8> = (0..len).map(|i| (i * 31 + 7) as u8).collect();
        let r: [u8; 32] = sha2::Sha256::digest(&d).into();
        assert_eq!(sha256(&d), r, "len {len}");
        let mut h = Sha256::new();
        for c in d.chunks(17) {
            h.update(c);
        }
        assert_eq!(h.finalize(), r);
    }
    let a = [3u8; 32];
    let b = [9u8; 32];
    let mut ab = a.to_vec();
    ab.extend_from_slice(&b);
    assert_eq!(hash2(&a, &b), sha256(&ab));
}

#[test]
fn zero_hashes_and_stream() {
    let zh = Zh::new();
    // known: zero_hashes[1] = sha256(0^64)
    assert_eq!(hex::encode(zh.0[1]), "f5a5fd42d16a20302798ef6ed309979b43003d2320d9f0e8ea9831a92759fb4b");
    for n in [1usize, 2, 3, 5, 8, 13, 100, 257] {
        let leaves: Vec<H> = (0..n).map(|i| sha256(&(i as u64).to_le_bytes())).collect();
        let mut st = ssz::Stream::new();
        leaves.iter().for_each(|l| st.push(*l));
        let flat: Vec<u8> = leaves.iter().flat_map(|l| l.iter().copied()).collect();
        for depth in [9u32, 15, 40] {
            assert_eq!(st.finish(depth, &zh).unwrap(), ssz::merkleize_bytes(&flat, depth, &zh).unwrap(), "n {n} d {depth}");
        }
        let layers = layers_from_leaves(leaves.clone(), &zh);
        assert_eq!(layers[40][0], st.finish(40, &zh).unwrap());
    }
}

#[test]
fn multiproof_matches_tree() {
    let zh = Zh::new();
    let n = 300usize;
    let old: Vec<H> = (0..n).map(|i| sha256(&[i as u8, 1])).collect();
    let mut new = old.clone();
    let open = [0u64, 1, 7, 8, 9, 150, 299, 300, 301];
    new.push(sha256(b"x300"));
    new.push(sha256(b"x301"));
    for &i in &open[..7] {
        new[i as usize] = sha256(&[i as u8, 2]);
    }
    let lo = layers_from_leaves(old.clone(), &zh);
    let ln = layers_from_leaves(new.clone(), &zh);
    let hl = helpers(&open, &ln, &zh);
    let nodes: Vec<(u64, H, H)> =
        open.iter().map(|&i| (i, old.get(i as usize).copied().unwrap_or(Z), new[i as usize])).collect();
    let mut it = hl.iter();
    let (ro, rn) = ssz::multiproof_two(nodes, 40, &mut it).unwrap();
    assert!(it.next().is_none());
    assert_eq!(ro, lo[40][0]);
    assert_eq!(rn, ln[40][0]);
}

#[test]
fn threshold_boundary_and_churn() {
    // exactly at the boundary passes, 1 gwei less fails
    let (w, inflow, outflow, t) = (1_000_000 * ETH as u128, 3 * ETH as u128, 5 * ETH as u128, 8500u16);
    let need = (t as u128 * (w + inflow) + 10_000 * outflow).div_ceil(10_000);
    assert!(threshold_holds(need, w, inflow, outflow, t));
    assert!(!threshold_holds(need - 1, w, inflow, outflow, t));
    assert!(!threshold_holds(u128::MAX, w, inflow, outflow, t), "overflow ⇒ false");
    // E churn: W = 35 M ETH ⇒ bc = 534 ETH (floored), ae = 256, cons = 278
    let (ae, x) = churn_e(35_000_000 * ETH as u128);
    assert_eq!(ae, 256 * ETH as u128);
    assert_eq!(x, 278 * ETH as u128); // consolidation churn = bc − ae
    let (ae, x) = churn_e(1000 * ETH as u128);
    assert_eq!((ae, x), (128 * ETH as u128, 0));
}

// ───────────── synthetic world (P3-B V1.1) ─────────────
//
// Table mode: V_init = 1000 (state S0), C0 = 1001 (S1), links 1001→1002→1003, C1 = 1002 (S2), L_max = 2 ⇒ the
// second link is forced to switch V_init → max Φ = C0 (transition with target C0, not on the spine).
// Rebind mode: V_init = C0 = 1001 (S1), same links, no transition.

fn sk(i: u64) -> Scalar {
    // #39 holds the negated key of #38 (aggregate-infinity case, §2.5.1 (c))
    if i == 39 {
        return -sk(38);
    }
    Scalar::from_raw([i * 7 + 11, 3, 0, 0])
}
fn pk_aff(i: u64) -> G1Affine {
    G1Affine::from(G1Projective::generator() * sk(i))
}

#[derive(Clone, Copy)]
struct V {
    eb: u64,
    act: u64,
    exit: u64,
    slashed: bool,
    wc: u8,
}

fn vbytes(i: u64, v: &V) -> [u8; 121] {
    let mut o = [0u8; 121];
    if i == 44 {
        o[0..48].fill(0xff); // illegal pubkey of a new NON-member: must be accepted (§2.2.1)
    } else {
        o[0..48].copy_from_slice(&pk_aff(i).to_compressed());
    }
    o[48..80].fill(v.wc);
    o[80..88].copy_from_slice(&v.eb.to_le_bytes());
    o[88] = v.slashed as u8;
    o[97..105].copy_from_slice(&v.act.to_le_bytes());
    o[105..113].copy_from_slice(&v.exit.to_le_bytes());
    o[113..121].copy_from_slice(&(if v.exit == FAR { FAR } else { v.exit + 256 }).to_le_bytes());
    o
}

const GVR: H = [0x42; 32];
const VER: [u8; 4] = [9, 9, 9, 9];
const E0: u64 = 1000;

#[derive(Clone)]
struct SynState {
    vals: Vec<[u8; 121]>,
    fields: [H; 64],
    header: Header,
    root: H,
    block_roots: Vec<H>,
    rho: H,
}

fn reg_rho(vals: &[[u8; 121]], zh: &Zh) -> H {
    let mut st = ssz::Stream::new();
    for v in vals {
        st.push(Validator::new(v).unwrap().htr());
    }
    st.finish(40, zh).unwrap()
}

struct StOpt {
    exit_btc: u64,
    state_slot_delta: i64,
    header_slot: Option<u64>,
}
const DEF: StOpt = StOpt { exit_btc: 0, state_slot_delta: 0, header_slot: None };

fn mk_state(epoch: u64, vals: Vec<[u8; 121]>, block_roots: Vec<H>, body_root: H, o: &StOpt, zh: &Zh) -> SynState {
    let slot = o.header_slot.unwrap_or(epoch * 32);
    let mut fields = [Z; 64];
    for (i, f) in fields.iter_mut().enumerate().take(38) {
        *f = sha256(&[i as u8, 0xaa]);
    }
    fields[1] = GVR;
    fields[2] = ssz::chunk_u64((slot as i64 + o.state_slot_delta) as u64);
    fields[3] = ssz::htr_fork(&VER, &VER, 0);
    let flat: Vec<u8> = block_roots.iter().flat_map(|r| r.iter().copied()).collect();
    fields[5] = ssz::merkleize_bytes(&flat, 13, zh).unwrap();
    let rho = reg_rho(&vals, zh);
    fields[11] = ssz::mix_len(&rho, vals.len() as u64);
    fields[29] = ssz::chunk_u64(0);
    fields[30] = ssz::chunk_u64(o.exit_btc);
    fields[32] = ssz::chunk_u64(0);
    let mut t = fields;
    let state_root = ssz::merkle_pow2(&mut t);
    let header = Header { slot, proposer_index: 5, parent_root: [1; 32], state_root, body_root };
    let root = ssz::htr_header(&header, zh);
    SynState { vals, fields, header, root, block_roots, rho }
}

fn open(s: &SynState) -> OpenM {
    OpenM { header: s.header, fields: s.fields, fork: (VER, VER, 0) }
}
fn viewm(s: &SynState) -> ViewM {
    ViewM { rho: s.rho, n: s.vals.len() as u64 }
}

fn domain() -> H {
    let fdr = hash2(&ssz::chunk_bytes(&VER), &GVR);
    let mut d = [0u8; 32];
    d[..4].copy_from_slice(&[1, 0, 0, 0]);
    d[4..].copy_from_slice(&fdr[..28]);
    d
}

fn att(signers: &[u64], slot: u64, bbr: u8, src: (u64, H), tgt: (u64, H), zh: &Zh) -> AttM {
    let mut data = [0u8; 128];
    data[0..8].copy_from_slice(&slot.to_le_bytes());
    data[16..48].fill(bbr);
    data[48..56].copy_from_slice(&src.0.to_le_bytes());
    data[56..88].copy_from_slice(&src.1);
    data[88..96].copy_from_slice(&tgt.0.to_le_bytes());
    data[96..128].copy_from_slice(&tgt.1);
    let dr = ssz::AttData { raw: &data }.htr(zh);
    let m = hash2(&dr, &domain());
    let h = <G2Projective as HashToCurve<ExpandMsgXmd<sha2::Sha256>>>::hash_to_curve([&m[..]], eth_fin_sp1_core::bls::DST);
    let mut sig = G2Projective::identity();
    for &i in signers {
        sig += h * sk(i);
    }
    let mut idx = signers.to_vec();
    idx.sort();
    AttM { idx, data, sig: G2Affine::from(sig).to_compressed() }
}

fn recs_of(vals: &[[u8; 121]], epoch: u64) -> Vec<Rec> {
    (0..vals.len() as u64)
        .filter_map(|i| {
            let v = Validator::new(&vals[i as usize]).unwrap();
            is_member(v.exit_epoch(), epoch)
                .then(|| Rec::from_validator(i, &v, eth_fin_sp1_core::bls::raw_from_be(&pk_aff(i).to_uncompressed())))
        })
        .collect()
}

fn acc_of(s: &SynState, epoch: u64) -> H {
    let recs = recs_of(&s.vals, epoch);
    let tr = table::table_root_recs(&recs).unwrap();
    table::accumulator(s.vals.len() as u64, &s.fields[11], recs.len() as u64, &tr, epoch, &s.root)
}

fn branch(roots: &[H], idx: usize) -> Vec<H> {
    let mut layer = roots.to_vec();
    let mut i = idx;
    let mut b = Vec::new();
    while layer.len() > 1 {
        b.push(layer[i ^ 1]);
        layer = layer.chunks(2).map(|c| hash2(&c[0], &c[1])).collect();
        i >>= 1;
    }
    b
}

struct World {
    w: WitM,
    s0: SynState,
    s1: SynState,
    s2: SynState,
}

struct WOpt {
    rebind: bool,
    exit_btc_v1: u64,
    s2_state_slot_delta: i64,
    s2_header_slot: Option<u64>,
    /// V1.1.1: C0 = (1001, root of the 1000 block) — whole epoch 1000 after its first slot empty; the forced
    /// transition V_init (1000, R0) → C0 (1001, R0) is same-root (empty open set, eviction by the new epoch)
    c0_same_root: bool,
    /// V1.1.1: C1 = (1002, root of the 1001 block) == C0.root
    c1_same_root: bool,
    /// V1.2: epoch of V_init (table mode). 995 ⇒ age at the first link (t = 1002) is 7 > A_VIEW ⇒ the transition
    /// to C0 happens before link 1; 996 ⇒ age 6 (no switch), the transition happens before link 2 (age 7).
    v_init_epoch: u64,
}
const WDEF: WOpt = WOpt {
    rebind: false,
    exit_btc_v1: 0,
    s2_state_slot_delta: 0,
    s2_header_slot: None,
    c0_same_root: false,
    c1_same_root: false,
    v_init_epoch: 995,
};

const BIG: u64 = 2048 * ETH;

fn world(o: &WOpt) -> World {
    let zh = Zh::new();
    let mut v0: Vec<V> = (0..40).map(|_| V { eb: BIG, act: 0, exit: FAR, slashed: false, wc: 1 }).collect();
    v0[30] = V { eb: BIG, act: 0, exit: 1100, slashed: true, wc: 1 }; // slashed, still active
    v0[31] = V { eb: 32 * ETH, act: FAR, exit: FAR, slashed: false, wc: 1 }; // pending (P_act)
    v0[32] = V { eb: 0, act: 0, exit: 900, slashed: false, wc: 1 }; // exited: non-member
    v0[33] = V { eb: BIG, act: 0, exit: 1001, slashed: false, wc: 1 }; // member at 1000, evicted at 1001
    let mut v1 = v0.clone();
    v1[5].eb = BIG - ETH;
    v1[7].wc = 2;
    v1[31].act = 1005;
    v1[34].exit = 1003;
    v1[36] = V { eb: BIG, act: 0, exit: 1050, slashed: true, wc: 1 };
    for _ in 0..4 {
        v1.push(V { eb: 32 * ETH, act: FAR, exit: FAR, slashed: false, wc: 3 }); // 40..43 pending members
    }
    v1.push(V { eb: 0, act: FAR, exit: 1001, slashed: false, wc: 4 }); // 44: new NON-member, illegal pubkey
    let vals0: Vec<[u8; 121]> = v0.iter().enumerate().map(|(i, v)| vbytes(i as u64, v)).collect();
    let vals1: Vec<[u8; 121]> = v1.iter().enumerate().map(|(i, v)| vbytes(i as u64, v)).collect();
    let ev = o.v_init_epoch;
    let s0 = mk_state(ev, vals0, vec![[7u8; 32]; 8192], [8; 32], &DEF, &zh);
    let mut br1 = vec![[7u8; 32]; 8192];
    br1[((ev * 32) % 8192) as usize] = s0.root;
    // C1 = 1002 body: payload fields + branch
    let mut pf: Vec<H> = (0..32).map(|i| if i < 17 { sha256(&[i as u8, 0x55]) } else { Z }).collect();
    pf[6] = ssz::chunk_u64(23_456_789);
    let mut t = pf.clone();
    let proot = ssz::merkle_pow2(&mut t);
    let bbr: Vec<H> = (0..4).map(|i| sha256(&[i as u8, 0x66])).collect();
    let body2 = ssz::branch_root(&proot, 9, &bbr);
    let body1 = if o.c1_same_root { body2 } else { [9; 32] };
    let s1 = mk_state(E0 + 1, vals1.clone(), br1, body1, &StOpt { exit_btc: o.exit_btc_v1, ..DEF }, &zh);
    let c0 = if o.c0_same_root { (E0 + 1, s0.root) } else { (E0 + 1, s1.root) };
    let mut br2 = vec![[7u8; 32]; 8192];
    br2[(((E0 + 1) * 32) % 8192) as usize] = c0.1;
    let s2 = mk_state(
        E0 + 2,
        vals1,
        br2,
        body2,
        &StOpt { exit_btc: 0, state_slot_delta: o.s2_state_slot_delta, header_slot: o.s2_header_slot },
        &zh,
    );
    let k1 = if o.c1_same_root { (E0 + 2, s1.root) } else { (E0 + 2, s2.root) };
    let k2 = (E0 + 3, sha256(b"k3"));
    // link 1 (t = 1002): table mode view V0 (Δ 2) / rebind view V1 (Δ 1). Signers active under both at 1002.
    let a1: Vec<u64> = (0..=20).collect();
    let a2: Vec<u64> = (15..=30).chain(35..=38).collect();
    let mut l1 = vec![att(&a1, (E0 + 2) * 32 + 3, 1, c0, k1, &zh), att(&a2, (E0 + 2) * 32 + 4, 2, c0, k1, &zh)];
    l1.sort_by_key(|a| crate::builder::att_leaf(a, &zh));
    // link 2 (t = 1003), view V1: active = 0..=30, 35..=39 (34 exits at 1003)
    let all: Vec<u64> = (0..=30).chain(35..=38).collect();
    let mut l2 = vec![att(&all, (E0 + 3) * 32 + 1, 3, k1, k2, &zh)];
    l2.sort_by_key(|a| crate::builder::att_leaf(a, &zh));
    // transition V0 → V1 (= C0) for the table-mode world
    let trans = if o.rebind {
        None
    } else if o.c0_same_root {
        Some(TransM { open: open(&s0), view: viewm(&s0), branches: vec![], ops: vec![], helpers: vec![] })
    } else {
        let mut ops = Vec::new();
        for i in 0..s1.vals.len() as u64 {
            let nb = s1.vals[i as usize];
            if (i as usize) < s0.vals.len() {
                if s0.vals[i as usize] != nb {
                    ops.push(OpM { i, old: Some(s0.vals[i as usize]), new: nb, xy: None });
                }
            } else {
                let m = is_member(Validator::new(&nb).unwrap().exit_epoch(), E0 + 1);
                ops.push(OpM { i, old: None, new: nb, xy: m.then(|| pk_aff(i).to_uncompressed()) });
            }
        }
        let leaves1: Vec<H> = s1.vals.iter().map(|v| Validator::new(v).unwrap().htr()).collect();
        let pos: Vec<u64> = ops.iter().map(|o| o.i).collect();
        let hl = helpers(&pos, &layers_from_leaves(leaves1, &zh), &zh);
        Some(TransM {
            open: open(&s1),
            view: viewm(&s1),
            branches: vec![branch(&s1.block_roots, ((ev * 32) % 8192) as usize)],
            ops,
            helpers: hl,
        })
    };
    let (view0, view0_v, reg, v_init) = if o.rebind {
        (
            open(&s1),
            viewm(&s1),
            RegM::Rebind {
                vals: s1.vals.iter().flat_map(|v| v.iter().copied()).collect(),
                coords: recs_of(&s1.vals, E0 + 1).iter().map(|r| pk_aff(r.index).to_uncompressed()).collect(),
            },
            None,
        )
    } else {
        (
            open(&s0),
            viewm(&s0),
            RegM::Table { recs: recs_of(&s0.vals, ev).iter().map(|r| r.to_bytes()).collect() },
            Some((ev, s0.root)),
        )
    };
    let w = WitM {
        params: ParamsM { gvr: GVR, t_bps: 8500, l_max: 64, forks: vec![(VER, 0, 1)] },
        c0,
        v_init,
        view0,
        view0_v,
        reg,
        links: if (E0 + 2) - ev > eth_fin_sp1_core::verify::A_VIEW {
            vec![LinkM { tgt: k1, trans, atts: l1 }, LinkM { tgt: k2, trans: None, atts: l2 }]
        } else {
            vec![LinkM { tgt: k1, trans: None, atts: l1 }, LinkM { tgt: k2, trans, atts: l2 }]
        },
        c1_open: if o.c1_same_root { open(&s1) } else { open(&s2) },
        c1_branch: if o.c1_same_root { vec![] } else { branch(&s2.block_roots, (((E0 + 1) * 32) % 8192) as usize) },
        payload_fields: pf,
        body_branch: bbr,
    };
    World { w, s0, s1, s2 }
}

fn be64(pv: &[u8], a: usize) -> u64 {
    u64::from_be_bytes(pv[a..a + 8].try_into().unwrap())
}

#[test]
fn synthetic_honest_accepts_both_modes() {
    for rebind in [false, true] {
        let wd = world(&WOpt { rebind, ..WDEF });
        let pv = verify(&wd.w.encode()).unwrap_or_else(|e| panic!("honest (rebind={rebind}): {e:?}"));
        assert_eq!(be64(&pv, 73), E0 + 2);
        assert_eq!(pv[81..113], wd.s2.root);
        assert_eq!(be64(&pv, 113), 23_456_789);
        assert_eq!(pv[303..335], wd.s2.header.state_root);
        assert_eq!(be64(&pv, 335), (E0 + 2) * 32);
        // final link t = 1003 under view V1: active = 0..=30, 35..=43? (40..43 pending) ⇒ 0..=30, 35..=39
        // W = 36 × 2048 − 1 ETH (#5); S excludes slashed #30, #36 and non-signer #39
        let w = 36 * BIG - ETH;
        assert_eq!(be64(&pv, 231), w);
        let s: u64 = (0..=30u64).chain(35..=38).filter(|i| *i != 30 && *i != 36).map(|i| if i == 5 { BIG - ETH } else { BIG }).sum();
        assert_eq!(be64(&pv, 223), s);
        // V1.1 drift: inflow = deposit 0 + P_act (40..43: 4 × 32 ETH) + Δ·(ae + cons) ; Δ = 1003 − 1001 = 2; bc = 128 ETH
        assert_eq!(be64(&pv, 386), 4 * 32 * ETH + 2 * 128 * ETH);
        assert_eq!(be64(&pv, 394), 2 * 128 * ETH);
        assert_eq!(u32::from_be_bytes(pv[379..383].try_into().unwrap()), 2);
        assert_eq!(u16::from_be_bytes([pv[383], pv[384]]), 2);
        // A1 = A(last view) = A(V1) (table: via transition, = rebuild; rebind: no transition)
        assert_eq!(pv[271..303], acc_of(&wd.s1, E0 + 1));
        if rebind {
            assert_eq!(pv[239..271], [0u8; 32]);
        } else {
            assert_eq!(pv[239..271], acc_of(&wd.s0, 995));
        }
    }
}

fn expect(w: &WitM, errs: &[Error]) {
    match verify(&w.encode()) {
        Err(e) => assert!(errs.contains(&e), "got {e:?}, expected one of {errs:?}"),
        Ok(_) => panic!("accepted, expected {errs:?}"),
    }
}

fn tr_mut(w: &mut WitM) -> &mut TransM {
    w.links[0].trans.as_mut().unwrap()
}

#[test]
fn synthetic_view_rule_and_openings_v11() {
    use Error as E;
    // V1.2 view rule: forced switch missing / unforced switch present
    let base = world(&WDEF).w;
    let mut w = base.clone();
    w.links[0].trans = None;
    expect(&w, &[E::ViewRule]);
    let mut w = base.clone();
    w.links[1].trans = base.links[0].trans.clone();
    expect(&w, &[E::ViewRule]);
    // age exactly 6 at link 1 (V_init 996): no switch there; age 7 at link 2: must switch (honest world accepts)
    let w6 = world(&WOpt { v_init_epoch: 996, ..WDEF }).w;
    assert!(w6.links[0].trans.is_none() && w6.links[1].trans.is_some());
    verify(&w6.encode()).expect("age 6 keep / age 7 switch");
    let mut w = w6.clone();
    w.links[0].trans = w6.links[1].trans.clone();
    w.links[1].trans = None;
    expect(&w, &[E::ViewRule]);
    // hard bound: rebind world (no switch, ages 1 and 2): L_max = 2 accepted, L_max = 1 rejected at link 2
    let mut w = world(&WOpt { rebind: true, ..WDEF }).w;
    w.params.l_max = 2;
    verify(&w.encode()).expect("t − V.epoch == L_max accepted");
    w.params.l_max = 1;
    expect(&w, &[E::Lookahead]);
    // state.slot ≠ header.slot on C1 opening
    expect(&world(&WOpt { s2_state_slot_delta: -1, ..WDEF }).w, &[E::Opening]);
    // C1 header.slot > start_slot(C1.epoch)
    expect(&world(&WOpt { s2_header_slot: Some((E0 + 2) * 32 + 1), ..WDEF }).w, &[E::Opening]);
    // spine segment to C1 out of window: header slot far before start_slot(C0) → not > start_slot(C0)
    expect(&world(&WOpt { s2_header_slot: Some((E0 + 1) * 32), ..WDEF }).w, &[E::Ancestry]);
    // V_init.epoch must be < C0.epoch
    let mut w = base.clone();
    w.v_init = Some((E0 + 1, base.v_init.unwrap().1));
    expect(&w, &[E::ViewRule]);
    // epoch ≥ 2^58
    let mut w = base.clone();
    w.links[1].tgt.0 = 1 << 58;
    expect(&w, &[E::Arith]);
    // |T| = 0
    let mut w = base.clone();
    w.reg = RegM::Table { recs: vec![] };
    expect(&w, &[E::Table]);
    // open set contains an unchanged index
    let mut w = base.clone();
    let t = tr_mut(&mut w);
    let o = t.ops.iter().find(|o| o.i == 5).unwrap().old.unwrap();
    let _ = o;
    let unchanged = world(&WDEF).s0.vals[6];
    let k = t.ops.iter().position(|o| o.i > 6).unwrap();
    t.ops.insert(k, OpM { i: 6, old: Some(unchanged), new: unchanged, xy: None });
    expect(&w, &[E::DiffShape]);
}

#[test]
fn synthetic_threshold_exact_with_p_act() {
    // Tune exit_balance_to_consume of V1 so the final link meets §2.4 with equality, then 1 gwei more ⇒ reject.
    // V_init 996 ⇒ link 1 uses V0, only the final link uses V1 (whose exit_balance_to_consume is tuned)
    let wd = world(&WOpt { v_init_epoch: 996, ..WDEF });
    let pv = verify(&wd.w.encode()).unwrap();
    let (s, w, inflow, outflow) =
        (be64(&pv, 223) as u128, be64(&pv, 231) as u128, be64(&pv, 386) as u128, be64(&pv, 394) as u128);
    let slack = s * 10_000 - (8500 * (w + inflow) + 10_000 * outflow);
    assert_eq!(slack % 10_000, 0);
    let x = (slack / 10_000) as u64;
    let ok = world(&WOpt { exit_btc_v1: x, v_init_epoch: 996, ..WDEF });
    verify(&ok.w.encode()).expect("exactly at the threshold (incl. P_act term) must pass");
    let bad = world(&WOpt { exit_btc_v1: x + 1, v_init_epoch: 996, ..WDEF });
    assert_eq!(verify(&bad.w.encode()), Err(Error::Threshold));
}

#[test]
fn synthetic_link_negatives() {
    use Error as E;
    let base = world(&WDEF).w;
    let zh = Zh::new();
    let (c0, k1) = (base.c0, base.links[0].tgt);
    // V1.2: signers outside T(V) reject (#32 non-member, #33 evicted at the switch to V1); #31 (pending) is zero weight
    for bad in [32u64, 33] {
        let mut w = base.clone();
        let signers: Vec<u64> = (0..=30).chain(35..=38).chain([bad]).collect();
        w.links[0].atts = vec![att(&signers, (E0 + 2) * 32 + 3, 1, c0, k1, &zh)];
        expect(&w, &[E::AttIndices]);
    }
    // aggregate public key = infinity (#39 = −#38) (§2.5.1 (c))
    {
        let mut w = base.clone();
        let mut a = w.links[0].atts.clone();
        a.push(att(&[38, 39], (E0 + 2) * 32 + 7, 4, c0, k1, &zh));
        a.sort_by_key(|x| crate::builder::att_leaf(x, &zh));
        w.links[0].atts = a;
        expect(&w, &[E::Signature]);
    }
    // below threshold
    {
        let mut w = base.clone();
        w.links[0].atts = vec![att(&(0..=25).collect::<Vec<_>>(), (E0 + 2) * 32 + 3, 1, c0, k1, &zh)];
        expect(&w, &[E::Threshold]);
    }
    // ZKA-01 replay
    {
        let mut w = base.clone();
        let a = w.links[1].atts[0].clone();
        w.links[1].atts.push(a);
        expect(&w, &[E::LeafOrder]);
    }
    // wrong signer set for a valid signature
    {
        let mut w = base.clone();
        w.links[1].atts[0].idx.retain(|&i| i != 0);
        expect(&w, &[E::BatchVerify]);
    }
    // signature encodings (§2.5.1 (a)): garbage, canonical infinity, non-canonical infinity, C = 0, x ≥ p, non-G2
    let mut inf = [0u8; 96];
    inf[0] = 0xc0;
    let s0 = base.links[1].atts[0].sig;
    let mut noncanon = s0;
    noncanon[0] |= 0x40;
    let mut c0flag = s0;
    c0flag[0] &= 0x7f;
    let mut xp = [0u8; 96];
    xp[..48].copy_from_slice(&eth_fin_sp1_core::bls::P_BE);
    xp[0] |= 0x80;
    for sig in [[0xc0u8; 96], inf, noncanon, c0flag, xp, non_subgroup_g2()] {
        let mut w = base.clone();
        w.links[1].atts[0].sig = sig;
        expect(&w, &[E::Signature]);
    }
}

/// A compressed G2 point on the curve but not in the r-order subgroup.
fn non_subgroup_g2() -> [u8; 96] {
    for k in 1u8..=255 {
        let mut b = [0u8; 96];
        b[0] = 0x80;
        b[95] = k;
        let p = G2Affine::from_compressed_unchecked(&b);
        if bool::from(p.is_some()) && !bool::from(p.unwrap().is_torsion_free()) {
            return b;
        }
    }
    panic!("no non-subgroup point found");
}

#[test]
fn synthetic_diff_negatives_m0e() {
    use Error as E;
    let base = world(&WDEF).w;
    let find = |w: &WitM, i: u64| w.links[0].trans.as_ref().unwrap().ops.iter().position(|o| o.i == i).unwrap();
    // d1 forge new exit to evict
    let mut w = base.clone();
    let k = find(&w, 5);
    tr_mut(&mut w).ops[k].new[105..113].copy_from_slice(&1001u64.to_le_bytes());
    expect(&w, &[E::RegistryRoot]);
    // d2 omit a change
    let mut w = base.clone();
    let k = find(&w, 36);
    tr_mut(&mut w).ops.remove(k);
    expect(&w, &[E::RegistryRoot, E::Wire]);
    // d3 omit a new index
    let mut w = base.clone();
    let k = find(&w, 42);
    tr_mut(&mut w).ops.remove(k);
    expect(&w, &[E::DiffShape]);
    // d6 table hides an opened member (#31) ⇒ P-14
    let mut w = base.clone();
    if let RegM::Table { recs } = &mut w.reg {
        let k = recs.iter().position(|r| u64::from_be_bytes(r[0..8].try_into().unwrap()) == 31).unwrap();
        recs.remove(k);
    }
    expect(&w, &[E::DiffCrossCheck]);
    // d7 table hides an unopened non-signer (#33) ⇒ accepted, prev_acc ≠ A(V_init) ⇒ L3 reject
    let wd = world(&WDEF);
    let mut w = wd.w.clone();
    if let RegM::Table { recs } = &mut w.reg {
        let k = recs.iter().position(|r| u64::from_be_bytes(r[0..8].try_into().unwrap()) == 33).unwrap();
        recs.remove(k);
    }
    let pv = verify(&w.encode()).expect("guest-level accept");
    assert_ne!(pv[239..271], acc_of(&wd.s0, 995));
    // P-14 record mismatch
    let mut w = base.clone();
    if let RegM::Table { recs } = &mut w.reg {
        let k = recs.iter().position(|r| u64::from_be_bytes(r[0..8].try_into().unwrap()) == 7).unwrap();
        recs[k][104..112].copy_from_slice(&(5 * ETH).to_be_bytes());
    }
    expect(&w, &[E::DiffCrossCheck]);
    // new member with wrong / off-curve coordinates
    let mut w = base.clone();
    let k = find(&w, 41);
    tr_mut(&mut w).ops[k].xy = Some(pk_aff(1).to_uncompressed());
    expect(&w, &[E::PubkeyInvalid]);
    let mut w = base.clone();
    let mut xy = pk_aff(41).to_uncompressed();
    xy[95] ^= 1;
    tr_mut(&mut w).ops[k].xy = Some(xy);
    expect(&w, &[E::PubkeyInvalid]);
    // table coordinate ≥ p (read check ⑤)
    let mut w = base.clone();
    if let RegM::Table { recs } = &mut w.reg {
        recs[0][56..104].copy_from_slice(&eth_fin_sp1_core::bls::P_BE);
    }
    expect(&w, &[E::Table]);
    // rebind coordinates mismatched
    let mut w = world(&WOpt { rebind: true, ..WDEF }).w;
    if let RegM::Rebind { coords, .. } = &mut w.reg {
        coords[3] = coords[4];
    }
    expect(&w, &[E::PubkeyInvalid]);
    // trailing byte
    let mut enc = base.encode();
    enc.push(0);
    assert_eq!(verify(&enc), Err(E::Wire));
}

#[test]
fn synthetic_d4_d5_p15_self_consistent_root() {
    // pubkey change / exit revive on #32 (non-member), with V1 re-derived so the SSZ roots match the forged leaf
    for (label, f) in [
        ("pubkey change", Box::new(|v: &mut [u8; 121]| v[0..48].copy_from_slice(&pk_aff(99).to_compressed())) as Box<dyn Fn(&mut [u8; 121])>),
        ("exit revive", Box::new(|v: &mut [u8; 121]| v[105..113].copy_from_slice(&FAR.to_le_bytes()))),
    ] {
        let zh = Zh::new();
        let wd = world(&WDEF);
        let mut vals1 = wd.s1.vals.clone();
        f(&mut vals1[32]);
        let s1b = mk_state(E0 + 1, vals1, wd.s1.block_roots.clone(), wd.s1.header.body_root, &DEF, &zh);
        let mut w = wd.w.clone();
        // C0 is the transition target ⇒ change C0 and rebuild links / C1 spine accordingly
        let c0 = (E0 + 1, s1b.root);
        let mut br2 = wd.s2.block_roots.clone();
        br2[(((E0 + 1) * 32) % 8192) as usize] = s1b.root;
        let s2b = mk_state(E0 + 2, wd.s2.vals.clone(), br2, wd.s2.header.body_root, &DEF, &zh);
        let k1 = (E0 + 2, s2b.root);
        let k2 = w.links[1].tgt;
        w.c0 = c0;
        let a1: Vec<u64> = (0..=30).chain(35..=38).collect();
        w.links[0].tgt = k1;
        w.links[0].atts = vec![att(&a1, (E0 + 2) * 32 + 3, 1, c0, k1, &zh)];
        w.links[1].atts = vec![att(&a1, (E0 + 3) * 32 + 1, 3, k1, k2, &zh)];
        let t = w.links[0].trans.as_mut().unwrap();
        t.open = open(&s1b);
        t.view = viewm(&s1b);
        let mut ops = t.ops.clone();
        ops.push(OpM { i: 32, old: Some(wd.s0.vals[32]), new: s1b.vals[32], xy: None });
        ops.sort_by_key(|o| o.i);
        let leaves: Vec<H> = s1b.vals.iter().map(|v| Validator::new(v).unwrap().htr()).collect();
        t.helpers = helpers(&ops.iter().map(|o| o.i).collect::<Vec<_>>(), &layers_from_leaves(leaves, &zh), &zh);
        t.ops = ops;
        w.c1_open = open(&s2b);
        w.c1_branch = branch(&s2b.block_roots, (((E0 + 1) * 32) % 8192) as usize);
        match verify(&w.encode()) {
            Err(e) => assert_eq!(e, Error::DiffMonotonic, "{label}"),
            Ok(_) => panic!("{label}: accepted"),
        }
    }
}

// ───────────── BLS test vectors (ethereum/bls12-381-tests v0.1.2), §2.5.1 self-check ─────────────

fn bls_dir() -> std::path::PathBuf {
    std::path::PathBuf::from(
        std::env::var("BLS_TESTS").unwrap_or_else(|_| "/data/niumeta-cargo/scratch/eth-fin-sp1-data/blst".into()),
    )
}

fn yaml_str(y: &str, key: &str) -> Option<String> {
    let i = y.find(&format!("{key}: "))? + key.len() + 2;
    let rest = &y[i..];
    let rest = rest.trim_start_matches(['\'', '"']);
    let end = rest.find(['\'', '"', '}', '\n', ',']).unwrap_or(rest.len());
    Some(rest[..end].trim().to_string())
}

#[test]
fn bls_vectors_deserialization_and_fav() {
    use eth_fin_sp1_core::bls;
    let d = bls_dir();
    let Ok(rd) = std::fs::read_dir(d.join("deserialization_G1")) else { return };
    let mut n = 0;
    for e in rd {
        let y = std::fs::read_to_string(e.unwrap().path()).unwrap();
        let pk = hex::decode(yaml_str(&y, "pubkey").unwrap().trim_start_matches("0x")).unwrap();
        let lib_ok = y.contains("output: true");
        // protocol rule: library result AND not infinity (§2.5.1 (a) I = 1 ⇒ reject)
        let ours = pk.len() == 48 && bls::decode_pk(pk[..].try_into().unwrap()).is_ok();
        let infinity = pk.first().is_some_and(|b| b & 0x40 != 0);
        assert_eq!(ours, lib_ok && !infinity, "{y}");
        n += 1;
    }
    for e in std::fs::read_dir(d.join("deserialization_G2")).unwrap() {
        let y = std::fs::read_to_string(e.unwrap().path()).unwrap();
        let s = hex::decode(yaml_str(&y, "signature").unwrap().trim_start_matches("0x")).unwrap();
        let lib_ok = y.contains("output: true");
        let ours = s.len() == 96 && bls::decode_sig(s[..].try_into().unwrap()).is_ok();
        let infinity = s.first().is_some_and(|b| b & 0x40 != 0);
        assert_eq!(ours, lib_ok && !infinity, "{y}");
        n += 1;
    }
    // fast_aggregate_verify: decode (a) + aggregate (c) + verify (e)
    for e in std::fs::read_dir(d.join("fast_aggregate_verify")).unwrap() {
        let p = e.unwrap().path();
        let y = std::fs::read_to_string(&p).unwrap();
        let expect = y.contains("output: true");
        let pks: Vec<Vec<u8>> = {
            let i = y.find("pubkeys:").unwrap();
            let seg = &y[i..y[i..].find("message").map(|k| i + k).unwrap()];
            seg.split('\'').filter(|s| s.starts_with("0x")).map(|s| hex::decode(&s[2..]).unwrap()).collect()
        };
        let msg = hex::decode(yaml_str(&y, "message").unwrap().trim_start_matches("0x")).unwrap();
        let sig = hex::decode(yaml_str(&y, "signature").unwrap().trim_start_matches("0x")).unwrap();
        let ours = (|| -> Option<bool> {
            let mut agg = bls::Agg::new();
            if pks.is_empty() {
                return Some(false);
            }
            for pk in &pks {
                agg.add(&bls::decode_pk(pk[..].try_into().ok()?).ok()?);
            }
            let apk = agg.finish()?;
            let s = bls::decode_sig(sig[..].try_into().ok()?).ok()?;
            Some(bls::verify_one(&apk, msg[..].try_into().ok()?, &s))
        })()
        .unwrap_or(false);
        assert_eq!(ours, expect, "{}", p.display());
        n += 1;
    }
    // hash_to_G2 (RFC 9380 vectors use the QUUX DST; same map, different DST)
    for e in std::fs::read_dir(d.join("hash_to_G2")).unwrap() {
        let y = std::fs::read_to_string(e.unwrap().path()).unwrap();
        let msg = yaml_str(&y, "msg").unwrap();
        let x = {
            let i = y.find("x: '").unwrap() + 4;
            y[i..i + y[i..].find('\'').unwrap()].to_string()
        };
        let dst = b"QUUX-V01-CS02-with-BLS12381G2_XMD:SHA-256_SSWU_RO_";
        let p = G2Affine::from(<G2Projective as HashToCurve<ExpandMsgXmd<sha2::Sha256>>>::hash_to_curve([msg.as_bytes()], dst));
        let u = p.to_uncompressed(); // x.c1 ‖ x.c0 ‖ y.c1 ‖ y.c0
        let want: Vec<&str> = x.split(',').map(|s| s.trim().trim_start_matches("0x")).collect();
        assert_eq!(hex::encode(&u[48..96]), want[0], "x.c0 {msg}");
        assert_eq!(hex::encode(&u[0..48]), want[1], "x.c1 {msg}");
        n += 1;
    }
    eprintln!("bls vectors checked: {n}");
    assert!(n > 40);
}

// ───────────── consensus-spec-tests v1.6.1 mainnet / fulu ssz_static (official vectors) ─────────────

fn snappy_block(b: &[u8]) -> Vec<u8> {
    let (mut n, mut sh, mut p) = (0usize, 0, 0);
    loop {
        let c = b[p];
        p += 1;
        n |= ((c & 0x7f) as usize) << sh;
        sh += 7;
        if c & 0x80 == 0 {
            break;
        }
    }
    let mut o: Vec<u8> = Vec::with_capacity(n);
    while p < b.len() {
        let tag = b[p];
        p += 1;
        match tag & 3 {
            0 => {
                let mut len = (tag >> 2) as usize;
                if len >= 60 {
                    let k = len - 59;
                    len = 0;
                    for i in 0..k {
                        len |= (b[p + i] as usize) << (8 * i);
                    }
                    p += k;
                }
                len += 1;
                o.extend_from_slice(&b[p..p + len]);
                p += len;
            }
            t => {
                let (len, off) = match t {
                    1 => {
                        let l = ((tag >> 2) & 7) as usize + 4;
                        let off = (((tag >> 5) as usize) << 8) | b[p] as usize;
                        p += 1;
                        (l, off)
                    }
                    2 => {
                        let off = u16::from_le_bytes([b[p], b[p + 1]]) as usize;
                        p += 2;
                        ((tag >> 2) as usize + 1, off)
                    }
                    _ => {
                        let off = u32::from_le_bytes(b[p..p + 4].try_into().unwrap()) as usize;
                        p += 4;
                        ((tag >> 2) as usize + 1, off)
                    }
                };
                let s = o.len() - off;
                for i in 0..len {
                    let x = o[s + i];
                    o.push(x);
                }
            }
        }
    }
    assert_eq!(o.len(), n);
    o
}

fn cst_cases(ty: &str) -> Vec<(Vec<u8>, H)> {
    let base = std::env::var("CST_DIR")
        .unwrap_or_else(|_| "/data/niumeta-cargo/scratch/eth-fin-sp1-data/cst/tests/mainnet/fulu/ssz_static".into());
    let dir = std::path::Path::new(&base).join(ty).join("ssz_random");
    let Ok(rd) = std::fs::read_dir(&dir) else { return vec![] };
    let mut out = Vec::new();
    for e in rd {
        let p = e.unwrap().path();
        let ser = snappy_block(&std::fs::read(p.join("serialized.ssz_snappy")).unwrap());
        let y = std::fs::read_to_string(p.join("roots.yaml")).unwrap();
        let r = y.split('\'').nth(1).unwrap();
        out.push((ser, hex::decode(&r[2..]).unwrap().try_into().unwrap()));
    }
    out
}

#[test]
fn official_ssz_static_vectors() {
    let zh = Zh::new();
    let mut total = 0;
    for (b, root) in cst_cases("IndexedAttestation") {
        let off = u32::from_le_bytes(b[0..4].try_into().unwrap()) as usize;
        assert_eq!(off, 228);
        let data: &[u8; 128] = b[4..132].try_into().unwrap();
        let sig: &[u8; 96] = b[132..228].try_into().unwrap();
        let idx = &b[228..];
        let dr = ssz::AttData { raw: data }.htr(&zh);
        assert_eq!(ssz::htr_indexed_attestation(idx, (idx.len() / 8) as u64, &dr, sig, &zh).unwrap(), root);
        total += 1;
    }
    for (b, root) in cst_cases("AttestationData") {
        assert_eq!(ssz::AttData { raw: b[..].try_into().unwrap() }.htr(&zh), root);
        total += 1;
    }
    for (b, root) in cst_cases("Validator") {
        assert_eq!(Validator::new(&b).unwrap().htr(), root);
        total += 1;
    }
    for (b, root) in cst_cases("BeaconBlockHeader") {
        let le = |a: usize| u64::from_le_bytes(b[a..a + 8].try_into().unwrap());
        let h = Header {
            slot: le(0),
            proposer_index: le(8),
            parent_root: b[16..48].try_into().unwrap(),
            state_root: b[48..80].try_into().unwrap(),
            body_root: b[80..112].try_into().unwrap(),
        };
        assert_eq!(ssz::htr_header(&h, &zh), root);
        total += 1;
    }
    for (b, root) in cst_cases("Checkpoint") {
        assert_eq!(ssz::htr_checkpoint(u64::from_le_bytes(b[0..8].try_into().unwrap()), &b[8..40].try_into().unwrap()), root);
        total += 1;
    }
    for (b, root) in cst_cases("Fork") {
        assert_eq!(ssz::htr_fork(&b[0..4].try_into().unwrap(), &b[4..8].try_into().unwrap(), u64::from_le_bytes(b[8..16].try_into().unwrap())), root);
        total += 1;
    }
    for (b, root) in cst_cases("BeaconState") {
        // host-side parser (untrusted builder) and the guest's 64-field state opening
        let st = crate::state::parse_state(b, true, &zh);
        assert_eq!(st.root(), root);
        total += 1;
    }
    eprintln!("official ssz_static vectors checked: {total}");
    if std::env::var("CST_DIR").is_ok() {
        assert!(total > 0);
    }
}

// ───────────── V1.1.1 regression (§4.3 item 3 V1.1.1 additions, §11.4) ─────────────

#[test]
fn v111_same_root_c1_equals_c0_root_accepted() {
    let wd = world(&WOpt { c1_same_root: true, ..WDEF });
    let pv = verify(&wd.w.encode()).unwrap_or_else(|e| panic!("{e:?}"));
    assert_eq!(pv[81..113], wd.s1.root, "C1.root == C0.root");
    assert_eq!(pv[41..73], wd.s1.root);
    assert_eq!(be64(&pv, 335), (E0 + 1) * 32, "C1 block slot = slot of the 1001 block");
}

#[test]
fn v111_same_root_view_transition_and_drift_sigma() {
    let wd = world(&WOpt { c0_same_root: true, ..WDEF });
    let pv = verify(&wd.w.encode()).unwrap_or_else(|e| panic!("{e:?}"));
    // last view = (1001, R0): T(v0) with exit ≤ 1001 evicted (#33); σ(V) = epoch(slot of R0) = 1000
    let recs: Vec<Rec> = recs_of(&wd.s0.vals, E0 + 1);
    let tr = table::table_root_recs(&recs).unwrap();
    let a = table::accumulator(wd.s0.vals.len() as u64, &wd.s0.fields[11], recs.len() as u64, &tr, E0 + 1, &wd.s0.root);
    assert_eq!(pv[271..303], a);
    // final link t = 1003: W under v0 = 37 × 2048 (#34 FAR, #36 unslashed in v0); S = signers minus slashed #30
    assert_eq!(be64(&pv, 231), 37 * BIG);
    // Δ = 1003 − 1001 = 2 for W / L_max, but Δ_d = 1003 − σ(V) = 3; P_act(v0) = #31 32 ETH; bc = 128 ETH
    // V1.2: σ(V) = 995 (the same-root view keeps the 995 block's state) ⇒ Δ_d = 1003 − 995 = 8
    assert_eq!(be64(&pv, 386), 32 * ETH + 8 * 128 * ETH);
    assert_eq!(be64(&pv, 394), 8 * 128 * ETH);
    assert_eq!(u16::from_be_bytes([pv[383], pv[384]]), 2, "max_lookahead_used counts V.epoch, not σ(V)");
}

#[test]
fn v111_threshold_boundary_under_sigma() {
    // exact under Δ_d passes, 1 gwei more outflow fails; the same input would pass if Δ were counted from V.epoch
    let base = world(&WOpt { c0_same_root: true, ..WDEF });
    let pv = verify(&base.w.encode()).unwrap();
    let (s, w, inflow, outflow) =
        (be64(&pv, 223) as u128, be64(&pv, 231) as u128, be64(&pv, 386) as u128, be64(&pv, 394) as u128);
    let slack = s * 10_000 - (8500 * (w + inflow) + 10_000 * outflow);
    assert_eq!(slack % 10_000, 0);
    let x = (slack / 10_000) as u64;
    // exit_balance_to_consume of the view (here v0, the same-root view) — rebuild with the tuned value
    let mut w_ok = base.w.clone();
    let mut w_bad = base.w.clone();
    for (wm, extra) in [(&mut w_ok, x), (&mut w_bad, x + 1)] {
        let zh = Zh::new();
        let s0b = mk_state(995, base.s0.vals.clone(), base.s0.block_roots.clone(), base.s0.header.body_root, &StOpt { exit_btc: extra, ..DEF }, &zh);
        // V_init and the same-root target are both the 1000 block; re-derive every root that depends on it
        let wd = world_with_s0(s0b);
        *wm = wd;
    }
    verify(&w_ok.encode()).expect("exact under Δ_d");
    assert_eq!(verify(&w_bad.encode()), Err(Error::Threshold));
    // the would-be V.epoch accounting has 128 ETH less in- and outflow ⇒ the bad witness would have passed
    let (i2, o2) = eth_fin_sp1_core::link::drift(0, x + 1, 0, 32 * ETH as u128, w, 2).unwrap();
    assert!(threshold_holds(s, w, i2, o2, 8500));
}

/// Same-root world rebuilt around a given 1000-block state (used to tune its exit_balance_to_consume).
fn world_with_s0(s0: SynState) -> WitM {
    let zh = Zh::new();
    let base = world(&WOpt { c0_same_root: true, ..WDEF });
    let mut w = base.w.clone();
    let c0 = (E0 + 1, s0.root);
    let mut br2 = base.s2.block_roots.clone();
    br2[(((E0 + 1) * 32) % 8192) as usize] = s0.root;
    let s2 = mk_state(E0 + 2, base.s2.vals.clone(), br2, base.s2.header.body_root, &DEF, &zh);
    let k1 = (E0 + 2, s2.root);
    let k2 = w.links[1].tgt;
    w.c0 = c0;
    w.v_init = Some((995, s0.root));
    w.view0 = open(&s0);
    let a1: Vec<u64> = (0..=20).collect();
    let a2: Vec<u64> = (15..=30).chain(35..=38).collect();
    let mut l1 = vec![att(&a1, (E0 + 2) * 32 + 3, 1, c0, k1, &zh), att(&a2, (E0 + 2) * 32 + 4, 2, c0, k1, &zh)];
    l1.sort_by_key(|a| crate::builder::att_leaf(a, &zh));
    let all: Vec<u64> = (0..=30).chain(35..=38).collect();
    w.links[0].tgt = k1;
    w.links[0].atts = l1;
    w.links[1].atts = vec![att(&all, (E0 + 3) * 32 + 1, 3, k1, k2, &zh)];
    let t = w.links[0].trans.as_mut().unwrap();
    t.open = open(&s0);
    w.c1_open = open(&s2);
    w.c1_branch = branch(&s2.block_roots, (((E0 + 1) * 32) % 8192) as usize);
    w
}

#[test]
fn v111_different_root_below_window_rejected() {
    // b.root ≠ a.root and header(b).slot ≤ start_slot(a.epoch) ⇒ reject (C1 spine)
    expect(&world(&WOpt { s2_header_slot: Some((E0 + 1) * 32), ..WDEF }).w, &[Error::Ancestry]);
}

#[test]
fn v111_lex_min_path_backtracks_late_justification() {
    // e → e+1 provable but a dead end (no link with source e+1); e → e+2 → e+3 feasible. C0 = 10, C1 = 12.
    let edges = [(10u64, 11u64), (10, 12), (12, 13), (11, 99)];
    let mut step = |_: &(), h: u64, t: u64, _fin: bool| edges.contains(&(h, t)).then_some(((), ()));
    let p = crate::builder::lex_min_path(10, 12, &(), &mut step).unwrap();
    assert_eq!(p.iter().map(|x| x.0).collect::<Vec<_>>(), vec![12, 13]);
    // lexicographic order: if both 10→11→12→13 and 10→12→13 are feasible, the first is chosen
    let edges2 = [(10u64, 11u64), (11, 12), (10, 12), (12, 13)];
    let mut step2 = |_: &(), h: u64, t: u64, _fin: bool| edges2.contains(&(h, t)).then_some(((), ()));
    let p2 = crate::builder::lex_min_path(10, 12, &(), &mut step2).unwrap();
    assert_eq!(p2.iter().map(|x| x.0).collect::<Vec<_>>(), vec![11, 12, 13]);
    // no feasible sequence
    let edges3 = [(10u64, 11u64), (11, 12)];
    let mut step3 = |_: &(), h: u64, t: u64, _fin: bool| edges3.contains(&(h, t)).then_some(((), ()));
    assert!(crate::builder::lex_min_path(10, 12, &(), &mut step3).is_none(), "no K_m+1 ⇒ job fails");
}

// ───────────── batch 2: remaining V1.1 view-rule mutations needing constructed states ─────────────

#[test]
fn v11_switch_to_non_latest_final_rejected() {
    // at link 2 Φ = {V_init 1000, C0 1001}; the rule targets C0. Supplying the older V_init opening instead
    // (i.e. "switching to a non-latest final checkpoint") must be rejected.
    let wd = world(&WDEF);
    let mut w = wd.w.clone();
    let t = w.links[0].trans.as_mut().unwrap();
    t.open = open(&wd.s0);
    t.view = viewm(&wd.s0);
    expect(&w, &[Error::Opening]);
}

#[test]
fn v11_checkpoint_left_by_non_adjacent_link_is_not_in_phi() {
    // V1.2: links 1001 → 1002 (age 7 ⇒ switch to C0 = 1001), 1002 → 1004 (non-adjacent; age 3, keep),
    // 1004 → 1010 (non-adjacent; age 9 > 6). 1002 and 1004 are left only by non-adjacent links ⇒ not in Φ ⇒ Φ's
    // newest is C0 = current view ⇒ the rule says KEEP. A witness carrying a transition there is rejected
    // (an implementation that admitted 1002 to Φ would demand a switch instead).
    let zh = Zh::new();
    let wd = world(&WDEF);
    let mut w = wd.w.clone();
    w.params.l_max = 64;
    let k1 = w.links[0].tgt;
    let k2 = (E0 + 4, sha256(b"k4"));
    let all: Vec<u64> = (0..=30).chain(35..=38).collect();
    w.links[1].tgt = k2;
    w.links[1].atts = vec![att(&all, (E0 + 4) * 32 + 1, 3, k1, k2, &zh)];
    let k3 = (E0 + 10, sha256(b"k10"));
    let mut w_keep = w.clone();
    w_keep.links.push(LinkM { tgt: k3, trans: None, atts: vec![] });
    // rule passes (keep); then the empty attestation list fails the threshold
    expect(&w_keep, &[Error::Threshold]);
    let mut w_sw = w.clone();
    w_sw.links.push(LinkM { tgt: k3, trans: wd.w.links[0].trans.clone(), atts: vec![] });
    expect(&w_sw, &[Error::ViewRule]);
}

#[test]
fn v12_zero_weight_participants() {
    // V1.2 (P-23): table members inactive at t join the aggregate with zero weight; non-members still reject.
    let zh = Zh::new();
    let wd = world(&WDEF);
    let base = verify(&wd.w.encode()).unwrap();
    let (c0, k1, k2) = (wd.w.c0, wd.w.links[0].tgt, wd.w.links[1].tgt);
    // link 2 (t = 1003, view V1): + #34 (exits at 1003 ⇒ inactive) and #31 (activation 1005 > t)
    let mut w = wd.w.clone();
    let signers: Vec<u64> = (0..=30).chain(35..=38).chain([31, 34]).collect();
    w.links[1].atts = vec![att(&signers, (E0 + 3) * 32 + 1, 3, k1, k2, &zh)];
    let pv = verify(&w.encode()).expect("zero-weight participants accepted");
    assert_eq!(pv[223..231], base[223..231], "S unchanged by zero-weight signers");
    // pending #40 (activation FAR) in link 1
    let mut w = wd.w.clone();
    let mut l1 = w.links[0].atts.clone();
    l1.push(att(&[40, 41], (E0 + 2) * 32 + 9, 5, c0, k1, &zh));
    l1.sort_by_key(|a| crate::builder::att_leaf(a, &zh));
    w.links[0].atts = l1;
    let pv = verify(&w.encode()).expect("pending signers are zero weight");
    assert_eq!(pv[223..231], base[223..231]);
    // #33 is not in T(V1) (evicted, exit 1001 ≤ 1001) and #44 not a member ⇒ reject
    for bad in [33u64, 44] {
        let mut w = wd.w.clone();
        let signers: Vec<u64> = (0..=30).chain(35..=38).chain([bad]).collect();
        w.links[1].atts = vec![att(&signers, (E0 + 3) * 32 + 1, 3, k1, k2, &zh)];
        expect(&w, &[Error::AttIndices]);
    }
}

// ---- status doc §9.6 (prove-raw / version) -------------------------------------------------------------------------------

#[test]
fn prove_error_classification() {
    use crate::prove_err_is_retryable as r;
    assert!(r("PROVE: CUDA error: out of memory"));
    assert!(r("PROVE: gpu device lost"));
    assert!(r("SETUP: No space left on device"));
    assert!(!r("PROVE: execution failed: program exited with code 1"));
    assert!(!r("SELF_VERIFY invalid proof"));
}

#[test]
fn reap_stat_parse_and_descendants() {
    use crate::reap::{descendants, parse_stat};
    assert_eq!(parse_stat("123 (sp1-gpu (x) server) S 45 1 1 0"), Some((123, 'S', 45)));
    assert_eq!(parse_stat("garbage"), None);
    let rows = [(10, 'S', 1), (11, 'S', 10), (12, 'S', 11), (13, 'S', 1), (14, 'S', 12)];
    let mut d = descendants(&rows, 10);
    d.sort();
    assert_eq!(d, vec![11, 12, 14]);
    assert!(descendants(&rows, 99).is_empty());
}

/// Exit path: a leftover descendant is killed and reaped, none survive; second call is a no-op.
#[cfg(target_os = "linux")]
#[test]
fn reap_kills_leftover_children() {
    use std::process::Command;
    use std::time::Duration;
    let mut c = Command::new("sh").args(["-c", "sleep 60 & wait"]).spawn().unwrap();
    std::thread::sleep(Duration::from_millis(300));
    let root = c.id() as i32;
    assert!(crate::reap::reap_tree(root, Duration::from_secs(5)) >= 1);
    assert_eq!(crate::reap::reap_tree(root, Duration::from_secs(5)), 0);
    let _ = c.kill();
    let _ = c.wait();
}

/// Reproducible-build ELF pin (status doc §11). Needs the ELF (`ETH_FIN_SP1_ELF`) and `--features sp1`; skipped otherwise.
#[cfg(feature = "sp1")]
#[test]
fn repro_elf_vkey_pin() {
    use sp1_sdk::blocking::prelude::*;
    use sp1_sdk::blocking::ProverClient;
    let Some(p) = std::env::var_os("ETH_FIN_SP1_ELF") else { return };
    let client = ProverClient::builder().cpu().build();
    let pk = client.setup(Elf::from(std::fs::read(p).unwrap())).unwrap();
    assert_eq!(hex::encode(pk.verifying_key().hash_bytes()), REPRO_VKEY_HASH_BYTES);
}

/// Reproducible-build vkey `hash_bytes` of the guest at this tree (`repro-build.sh`, P3-M1 §11; REIMB-R2 PV 434 B).
/// Pre-REIMB value (PV 402 B, retired): 13c1701a669a3c440efc43e12c9cde504f39339216368e3925cb9a10362f6409.
#[cfg_attr(not(feature = "sp1"), allow(dead_code))]
pub const REPRO_VKEY_HASH_BYTES: &str = "5ec448873bc894681835d6a90f61d9d745e730057be0ba543452201d67fb3de4";

// ---- REIMB-R2 (P3-B V1.2.2, feature 201): `reimb_recipient` echo at PV 402..434 ------------------------------------------

/// sha256 of the 402 B PV of `world(WOpt { rebind, ..WDEF })` as emitted by the **pre-REIMB** guest logic (core at
/// a44598349, PV 402 B). The 434 B PV must keep exactly this prefix.
const PRE_REIMB_PV402_SHA256: [(bool, &str); 2] = [
    (false, "ed05fb7af8ae44f261d0d31af415e11f7a57bec915b6c30ab85c17253912ffe8"),
    (true, "71a98feaae5926b37a6bf8efb60998b7e2a86bdb8e6a3c345eb0afb4b0a0938a"),
];

fn recipients() -> [[u8; 32]; 3] {
    [crate::VOLUNTEER, [0xff; 32], core::array::from_fn(|i| i as u8 + 1)]
}

#[test]
fn reimb_recipient_echo_prefix_unchanged() {
    use eth_fin_sp1_core::pv::{PV_BASE_LEN, REIMB_RECIPIENT_LEN, REIMB_RECIPIENT_OFFSET};
    assert_eq!((PV_BASE_LEN, REIMB_RECIPIENT_OFFSET, REIMB_RECIPIENT_LEN, PV_LEN), (402, 402, 32, 434));
    for (rebind, golden) in PRE_REIMB_PV402_SHA256 {
        let enc = world(&WOpt { rebind, ..WDEF }).w.encode();
        for rr in recipients() {
            let pv = eth_fin_sp1_core::verify(&enc, &rr).unwrap();
            assert_eq!(pv[0], 1, "version byte stays 1");
            assert_eq!(hex::encode(sha256(&pv[..402])), golden, "402 B prefix == pre-REIMB PV (rebind={rebind})");
            assert_eq!(pv[402..], rr, "recipient echoed verbatim");
        }
        // all-zero in ⇒ all-zero out (volunteer)
        assert_eq!(eth_fin_sp1_core::verify(&enc, &crate::VOLUNTEER).unwrap()[402..], [0u8; 32]);
    }
    // the recipient never changes the accept set: a rejected witness stays rejected with the same error
    let mut enc = world(&WDEF).w.encode();
    enc.push(0);
    for rr in recipients() {
        assert_eq!(eth_fin_sp1_core::verify(&enc, &rr), Err(Error::Wire));
    }
}

#[test]
fn reimb_recipient_cli_parse() {
    use crate::parse_recipient as p;
    assert_eq!(p(&"00".repeat(32)), Ok([0u8; 32]));
    assert_eq!(p(&format!("0x{}", "aB".repeat(32))), Ok([0xab; 32]));
    assert!(p(&"00".repeat(31)).is_err());
    assert!(p(&"00".repeat(33)).is_err());
    assert!(p(&"zz".repeat(32)).is_err());
    assert!(p("").is_err());
}

/// Execution mode (SP1 executor, no proof) of the real guest ELF: PV == native, 402 B prefix == pre-REIMB golden,
/// recipient echoed; a recipient input that is not exactly 32 B is rejected. Needs `ETH_FIN_SP1_ELF`; skipped otherwise.
#[cfg(feature = "sp1")]
#[test]
fn reimb_recipient_echo_in_executor() {
    use sp1_sdk::blocking::prelude::*;
    use sp1_sdk::blocking::ProverClient;
    let Some(p) = std::env::var_os("ETH_FIN_SP1_ELF") else { return };
    let client = ProverClient::builder().cpu().build();
    let elf = Elf::from(std::fs::read(p).unwrap());
    for (rebind, golden) in PRE_REIMB_PV402_SHA256 {
        let enc = world(&WOpt { rebind, ..WDEF }).w.encode();
        for rr in [crate::VOLUNTEER, recipients()[2]] {
            let (pv, _) = crate::exec_one(&client, &elf, enc.clone(), &rr).unwrap();
            assert_eq!(pv, eth_fin_sp1_core::verify(&enc, &rr).unwrap().to_vec(), "executor PV == native PV");
            assert_eq!(pv.len(), PV_LEN);
            assert_eq!(hex::encode(sha256(&pv[..402])), golden);
            assert_eq!(pv[402..], rr);
        }
    }
    // a recipient input that is not exactly 32 B: the guest panics (`Wire`) before committing anything. The SP1 6.10
    // executor may report that as Err or as Ok with an empty PV; either way no 434 B PV exists.
    let enc = world(&WDEF).w.encode();
    for bad in [&[0u8; 31][..], &[0u8; 33][..], &[][..]] {
        match crate::exec_one(&client, &elf, enc.clone(), bad) {
            Err(_) => {}
            Ok((pv, _)) => assert!(pv.is_empty(), "bad recipient length {} committed a PV", bad.len()),
        }
    }
}
