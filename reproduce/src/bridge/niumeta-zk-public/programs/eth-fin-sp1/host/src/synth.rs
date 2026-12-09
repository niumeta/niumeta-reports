//! Synthetic rebind witnesses of configurable size (batch 2 item 1: rebind cost by extrapolation).
//! Rebind mode, V_init = C0 = (1001, R1) with n validators of which the first m are members (real keys, active,
//! 32 ETH); the rest are already exited (exit 900, arbitrary pubkey bytes — non-members are not key-checked,
//! §2.2.1). Links 1001 → 1002 (= C1) → 1003, one aggregate per link signed by every member.

use crate::model::*;
use eth_fin_sp1_core::sha::{hash2, sha256};
use eth_fin_sp1_core::ssz::{self, Header, Validator, Zh, H, Z};
use sp1_bls12_381::hash_to_curve::{ExpandMsgXmd, HashToCurve};
use sp1_bls12_381::{G1Affine, G1Projective, G2Affine, G2Projective, Scalar};

const ETH: u64 = 1_000_000_000;
const FAR: u64 = u64::MAX;
const GVR: H = [0x42; 32];
const VER: [u8; 4] = [9, 9, 9, 9];

fn sk(i: u64) -> Scalar {
    Scalar::from_raw([i * 7 + 11, 3, 0, 0])
}

fn state(epoch: u64, vals: &[[u8; 121]], block_roots: &[H], body_root: H, zh: &Zh) -> (OpenM, ViewM, H) {
    let mut fields = [Z; 64];
    for (i, f) in fields.iter_mut().enumerate().take(38) {
        *f = sha256(&[i as u8, 0xaa]);
    }
    fields[1] = GVR;
    fields[2] = ssz::chunk_u64(epoch * 32);
    fields[3] = ssz::htr_fork(&VER, &VER, 0);
    let flat: Vec<u8> = block_roots.iter().flat_map(|r| r.iter().copied()).collect();
    fields[5] = ssz::merkleize_bytes(&flat, 13, zh).unwrap();
    let mut st = ssz::Stream::new();
    for v in vals {
        st.push(Validator::new(v).unwrap().htr());
    }
    let rho = st.finish(40, zh).unwrap();
    fields[11] = ssz::mix_len(&rho, vals.len() as u64);
    for k in [29, 30, 32] {
        fields[k] = ssz::chunk_u64(0);
    }
    let mut t = fields;
    let state_root = ssz::merkle_pow2(&mut t);
    let header = Header { slot: epoch * 32, proposer_index: 5, parent_root: [1; 32], state_root, body_root };
    let root = ssz::htr_header(&header, zh);
    (OpenM { header, fields, fork: (VER, VER, 0) }, ViewM { rho, n: vals.len() as u64 }, root)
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

pub fn synth_rebind(n: usize, m: usize) -> WitM {
    assert!(m >= 1 && m <= n);
    let zh = Zh::new();
    let e0 = 1001u64;
    let mut coords = Vec::with_capacity(m);
    let vals: Vec<[u8; 121]> = (0..n as u64)
        .map(|i| {
            let mut o = [0u8; 121];
            let member = (i as usize) < m;
            if member {
                let p = G1Affine::from(G1Projective::generator() * sk(i));
                o[0..48].copy_from_slice(&p.to_compressed());
                coords.push(p.to_uncompressed());
            } else {
                o[0..48].copy_from_slice(&sha256(&i.to_le_bytes())[..].repeat(2)[..48]);
            }
            o[48..80].fill(1);
            o[80..88].copy_from_slice(&(if member { 32 * ETH } else { 0 }).to_le_bytes());
            let exit = if member { FAR } else { 900 };
            o[105..113].copy_from_slice(&exit.to_le_bytes());
            o[113..121].copy_from_slice(&(if member { FAR } else { 1156 }).to_le_bytes());
            o
        })
        .collect();
    // C1 body
    let mut pf: Vec<H> = (0..32).map(|i| if i < 17 { sha256(&[i as u8, 0x55]) } else { Z }).collect();
    pf[6] = ssz::chunk_u64(1_000_000);
    let mut t = pf.clone();
    let proot = ssz::merkle_pow2(&mut t);
    let bbr: Vec<H> = (0..4).map(|i| sha256(&[i as u8, 0x66])).collect();
    let body2 = ssz::branch_root(&proot, 9, &bbr);
    let br1 = vec![[7u8; 32]; 8192];
    let (o1, v1, r1) = state(e0, &vals, &br1, [9; 32], &zh);
    let mut br2 = vec![[7u8; 32]; 8192];
    br2[((e0 * 32) % 8192) as usize] = r1;
    let (o2, _, r2) = state(e0 + 1, &vals, &br2, body2, &zh);
    let c0 = (e0, r1);
    let k1 = (e0 + 1, r2);
    let k2 = (e0 + 2, sha256(b"k2"));
    let skm: Scalar = (0..m as u64).map(sk).fold(Scalar::zero(), |a, b| a + b);
    let fdr = hash2(&ssz::chunk_bytes(&VER), &GVR);
    let mut dom = [0u8; 32];
    dom[..4].copy_from_slice(&[1, 0, 0, 0]);
    dom[4..].copy_from_slice(&fdr[..28]);
    let att = |slot: u64, src: (u64, H), tgt: (u64, H)| {
        let mut data = [0u8; 128];
        data[0..8].copy_from_slice(&slot.to_le_bytes());
        data[48..56].copy_from_slice(&src.0.to_le_bytes());
        data[56..88].copy_from_slice(&src.1);
        data[88..96].copy_from_slice(&tgt.0.to_le_bytes());
        data[96..128].copy_from_slice(&tgt.1);
        let mr = hash2(&ssz::AttData { raw: &data }.htr(&zh), &dom);
        let h = <G2Projective as HashToCurve<ExpandMsgXmd<sha2::Sha256>>>::hash_to_curve([&mr[..]], eth_fin_sp1_core::bls::DST);
        AttM { idx: (0..m as u64).collect(), data, sig: G2Affine::from(h * skm).to_compressed() }
    };
    WitM {
        params: ParamsM { gvr: GVR, t_bps: 8500, l_max: 64, forks: vec![(VER, 0, 1)] },
        c0,
        v_init: None,
        view0: o1,
        view0_v: v1,
        reg: RegM::Rebind { vals: vals.iter().flat_map(|v| v.iter().copied()).collect(), coords },
        links: vec![
            LinkM { tgt: k1, trans: None, atts: vec![att(k1.0 * 32 + 1, c0, k1)] },
            LinkM { tgt: k2, trans: None, atts: vec![att(k2.0 * 32 + 1, k1, k2)] },
        ],
        c1_open: o2,
        c1_branch: branch(&br2, ((e0 * 32) % 8192) as usize),
        payload_fields: pf,
        body_branch: bbr,
    }
}
