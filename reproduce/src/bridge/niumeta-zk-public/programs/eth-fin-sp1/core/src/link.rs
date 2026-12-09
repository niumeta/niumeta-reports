//! One supermajority link (s → t) in "index mode" (P3-B §2.5), with the drift-bounded threshold (§2.4).

use crate::bls::{self, Agg, RawPk};
use crate::err::{Error, R};
use crate::params::{Params, DOMAIN_BEACON_ATTESTER, SLOTS_PER_EPOCH};
use crate::sha::{hash2, Sha256};
use crate::ssz::{self, AttData, Zh, H, ATT_DATA_LEN, ELECTRA_MAX_INDICES};
use crate::table::Registry;
use crate::wire::Rd;
use alloc::collections::BTreeMap;
use alloc::vec::Vec;
use sp1_bls12_381::G2Affine;

/// Per-view lookup state shared by all links that use the view.
pub struct ViewCtx<'a> {
    pub reg: &'a Registry,
    pub pos: &'a [u32],
    pub w: &'a [u128],
    pub deposit_btc: u64,
    pub exit_btc: u64,
    pub cons_btc: u64,
    /// P_act(V): members with activation_epoch = FAR (§2.2.3)
    pub p_act: u128,
    /// σ(V) = epoch(header(V.root).slot) ≤ V.epoch
    pub sigma: u64,
}

#[derive(Clone, Copy, Debug)]
pub struct LinkOut {
    pub digest: H,
    pub s: u128,
    pub w: u128,
    pub inflow: u128,
    pub outflow: u128,
    pub delta: u64,
}

const GWEI_PER_ETH: u128 = 1_000_000_000;

/// E tier churn (Electra / Fulu): bc = max(128 ETH, W // 65536) minus bc mod 1 ETH; ae = min(256 ETH, bc);
/// activation = exit churn = ae; consolidation churn = bc − ae.  Returns (ae, cons).
pub fn churn_e(w: u128) -> (u128, u128) {
    let mut bc = core::cmp::max(128 * GWEI_PER_ETH, w / 65_536);
    bc -= bc % GWEI_PER_ETH;
    let ae = core::cmp::min(256 * GWEI_PER_ETH, bc);
    (ae, bc - ae)
}

/// §2.4 (V1.1), E tier: inflow = deposit_btc + P_act + Δ·(activation + consolidation churn);
/// outflow = exit_btc + consolidation_btc + Δ·(exit + consolidation churn). u128, overflow ⇒ reject.
pub fn drift(deposit_btc: u64, exit_btc: u64, cons_btc: u64, p_act: u128, w: u128, delta: u64) -> R<(u128, u128)> {
    let (ae, cons) = churn_e(w);
    let d = delta as u128;
    let per = ae + cons;
    let inflow = (deposit_btc as u128)
        .checked_add(p_act)
        .and_then(|x| x.checked_add(d.checked_mul(per)?))
        .ok_or(Error::Threshold)?;
    let outflow = (exit_btc as u128)
        .checked_add(cons_btc as u128)
        .and_then(|x| x.checked_add(d.checked_mul(per)?))
        .ok_or(Error::Threshold)?;
    Ok((inflow, outflow))
}

/// S·10000 ≥ T·(W + inflow) + 10000·outflow (u128, overflow ⇒ false).
pub fn threshold_holds(s: u128, w: u128, inflow: u128, outflow: u128, t_bps: u16) -> bool {
    let lhs = s.checked_mul(10_000);
    let rhs = w
        .checked_add(inflow)
        .and_then(|x| x.checked_mul(t_bps as u128))
        .and_then(|x| outflow.checked_mul(10_000).and_then(|o| x.checked_add(o)));
    matches!((lhs, rhs), (Some(l), Some(r)) if l >= r)
}

use crate::mark;

/// `compute_domain(DOMAIN_BEACON_ATTESTER, F(t).version, gvr)` (E tier).
pub fn attester_domain(p: &Params, t: u64) -> R<H> {
    let fork = p.fork_e(t)?;
    let fdr = hash2(&ssz::chunk_bytes(&fork.version), &p.gvr);
    let mut domain = [0u8; 32];
    domain[..4].copy_from_slice(&DOMAIN_BEACON_ATTESTER);
    domain[4..].copy_from_slice(&fdr[..28]);
    Ok(domain)
}

struct Item {
    apk: RawPk,
    sig: G2Affine,
    msg: usize,
}

/// Verify one link. `src` / `tgt` = (epoch, root). The witness supplies the attestations (P3-B §2.5 checks 1–6).
#[allow(clippy::too_many_arguments)]
pub fn verify_link(
    r: &mut Rd,
    p: &Params,
    v: &ViewCtx,
    src: (u64, H),
    tgt: (u64, H),
    zh: &Zh,
) -> R<LinkOut> {
    let t = tgt.0;
    let view_epoch = v.reg.epoch;
    if t <= view_epoch || t - view_epoch > p.l_max as u64 {
        return Err(Error::Lookahead);
    }
    let delta = t - view_epoch;
    // P-4: domain by F(target.epoch)
    let domain = attester_domain(p, t)?;

    let n_att = r.u32()? as usize;
    if n_att == 0 {
        return Err(Error::Threshold);
    }
    let mut bitmap = alloc::vec![0u64; (v.reg.n as usize).div_ceil(64)];
    let mut s: u128 = 0;
    let mut leaves: Vec<H> = Vec::with_capacity(n_att);
    let mut items: Vec<Item> = Vec::with_capacity(n_att);
    let mut msgs: BTreeMap<H, usize> = BTreeMap::new();
    let mut msg_roots: Vec<H> = Vec::new();
    mark("atts", true);
    for _ in 0..n_att {
        let k = r.u32()? as usize;
        if k == 0 || k > ELECTRA_MAX_INDICES {
            return Err(Error::AttIndices);
        }
        let idx = r.take(8 * k)?;
        let data = AttData { raw: r.arr::<ATT_DATA_LEN>()? };
        let sig_b = r.arr::<96>()?;
        // 1. data checks (P-3): source / target byte-equal, target.epoch == epoch(slot), E: index == 0
        if data.source_epoch() != src.0
            || data.source_root() != src.1
            || data.target_epoch() != tgt.0
            || data.target_root() != tgt.1
            || data.slot() / SLOTS_PER_EPOCH != t
            || data.index() != 0
        {
            return Err(Error::AttData);
        }
        // leaf (and §1.5 ordering, check 5)
        let data_root = data.htr(zh);
        let leaf = ssz::htr_indexed_attestation(idx, k as u64, &data_root, sig_b, zh)?;
        if leaves.last().is_some_and(|l| *l >= leaf) {
            return Err(Error::LeafOrder);
        }
        leaves.push(leaf);
        // 2 + 4. indices: non-empty, strictly increasing, < n, member & active at t; count on 0→1 only (P-1, P-2)
        let mut agg = Agg::new();
        let mut prev: Option<u64> = None;
        for c in idx.chunks_exact(8) {
            let i = u64::from_le_bytes(c.try_into().unwrap());
            if prev.is_some_and(|q| i <= q) || i >= v.reg.n {
                return Err(Error::AttIndices);
            }
            prev = Some(i);
            let ps = v.pos[i as usize];
            if ps == u32::MAX {
                return Err(Error::AttIndices); // not in T(V) ⇒ no trusted key ⇒ reject (P-5)
            }
            let rec = &v.reg.recs[ps as usize];
            // V1.2 (P-23): table members inactive at t (activation_epoch > t incl. FAR, or exit_epoch ≤ t) are
            // zero-weight participants — their key joins the aggregate, they never count in S
            agg.add(&rec.pk);
            let (wi, bi) = ((i / 64) as usize, i % 64);
            if bitmap[wi] >> bi & 1 == 0 {
                bitmap[wi] |= 1 << bi;
                if !rec.slashed && rec.act <= t && t < rec.exit {
                    s += rec.eb as u128;
                }
            }
        }
        // 3. signature (P-4)
        let apk = agg.finish().ok_or(Error::Signature)?;
        let sig = bls::decode_sig(sig_b)?;
        let signing_root = hash2(&data_root, &domain);
        let m = *msgs.entry(signing_root).or_insert_with(|| {
            msg_roots.push(signing_root);
            msg_roots.len() - 1
        });
        items.push(Item { apk, sig, msg: m });
    }
    mark("atts", false);

    // §1.5 link digest
    let mut h = Sha256::new();
    h.update(b"NiuMeta_EthAttLink_v1");
    h.update(&src.0.to_be_bytes());
    h.update(&src.1);
    h.update(&tgt.0.to_be_bytes());
    h.update(&tgt.1);
    h.update(&(n_att as u32).to_be_bytes());
    for l in &leaves {
        h.update(l);
    }
    let digest = h.finalize();

    // 6. batched pairing, Fiat–Shamir coefficients from the link digest (which covers every leaf) (P-13)
    mark("batch", true);
    let mut seed_h = Sha256::new();
    seed_h.update(b"NiuMeta_EthFinSP1_BatchFS_v1");
    seed_h.update(&digest);
    let seed = seed_h.finalize();
    let mut rs: Vec<u128> = Vec::with_capacity(items.len());
    for k in 0..items.len() {
        let mut hk = Sha256::new();
        hk.update(&seed);
        hk.update(&(k as u32).to_be_bytes());
        let o = hk.finalize();
        let mut rv = u128::from_le_bytes(o[..16].try_into().unwrap());
        if rv == 0 {
            rv = 1;
        }
        rs.push(rv);
    }
    let mut groups: Vec<Agg> = (0..msg_roots.len()).map(|_| Agg::new()).collect();
    for (k, it) in items.iter().enumerate() {
        groups[it.msg].add(&bls::smul(&it.apk, rs[k]));
    }
    let sigs: Vec<G2Affine> = items.iter().map(|i| i.sig).collect();
    let sig_sum = bls::g2_msm(&sigs, &rs);
    let pairs: Vec<(Option<RawPk>, G2Affine)> =
        groups.iter().zip(msg_roots.iter()).map(|(g, m)| (g.finish(), bls::hash_to_g2(m))).collect();
    let ok = bls::batch_pairing_ok(&pairs, &sig_sum);
    mark("batch", false);
    if !ok {
        return Err(Error::BatchVerify);
    }

    // §2.4 drift bound + threshold (P-6)
    let w = v.w[delta as usize];
    if w == 0 {
        return Err(Error::Threshold);
    }
    // V1.1.1: W / churn / P_act at t (Δ = t − V.epoch selects W(t)); the drift count uses Δ_d = t − σ(V) ≥ Δ
    let delta_d = t - v.sigma;
    let (inflow, outflow) = drift(v.deposit_btc, v.exit_btc, v.cons_btc, v.p_act, w, delta_d)?;
    // P-21: every link's W, S, inflow, outflow ≤ 2^64 − 1
    let m = u64::MAX as u128;
    if w > m || s > m || inflow > m || outflow > m {
        return Err(Error::Threshold);
    }
    if !threshold_holds(s, w, inflow, outflow, p.threshold_bps) {
        return Err(Error::Threshold);
    }
    Ok(LinkOut { digest, s, w, inflow, outflow, delta })
}
