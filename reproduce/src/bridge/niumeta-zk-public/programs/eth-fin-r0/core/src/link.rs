//! One FFG link `s → t` in index mode (P3-B §2.5) with the drift-bounded threshold (§2.4).
//!
//! Checks per attestation (any failure rejects the whole proof, P-5):
//! 1. `data.source == s`, `data.target == t` byte for byte; `t == epoch(data.slot)` (P-3); E tier `data.index == 0`;
//! 2. `attesting_indices` non-empty, ≤ 131072, strictly increasing, each `< n_V`, each a member of T(V)
//!    (V1.2 P-23: members inactive at `t` are zero-weight participants — in the aggregate key, not in S);
//! 3. canonical G2 signature in the subgroup, not identity; aggregate key (sum of listed view keys) not identity;
//!    batched FastAggregateVerify with Fiat–Shamir coefficients (P-4, P-13);
//! 4. per-link validator bitmap: balance counted only on a 0→1 flip and only for unslashed members active at `t`;
//!    slashed and zero-weight attesters aggregate but never count (P-1, P-2, P-6, P-23);
//! 5. leaves (`hash_tree_root(IndexedAttestation)`) strictly ascending within the link (P-1).

use crate::bls::{batch_verify_m, decode_signature_with_y, fs_seed, BatchItem};
use crate::input::{Reader, Source};
use crate::sha::Stream;
use crate::ssz::{
    attester_domain, indexed_attestation_root, signing_root, AttData, IndicesRoot, Zh, MAX_ATTESTING_INDICES,
    SLOTS_PER_EPOCH,
};
use crate::table::View;
use crate::{Reject, R};
use alloc::vec;
use alloc::vec::Vec;
use crate::g1acc::Acc;

/// Link digest domain (P3-B §1.5).
pub const LINK_DOMAIN: &[u8] = b"NiuMeta_EthAttLink_v1";
/// Window width (validator indices) of the paging-friendly scan. The scan bound is the actual length of the
/// scanned map (`view.map.len()`), never a witness-reported count (M2 root cause, P3-B §4.3 regression gate).
pub const SCAN_WINDOW: u64 = 4096;

/// 1 ETH in gwei (EFFECTIVE_BALANCE_INCREMENT).
pub const GWEI_PER_ETH: u128 = 1_000_000_000;

/// Result of one verified link.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct LinkOut {
    /// link digest (§1.5)
    pub digest: [u8; 32],
    /// S: participating effective balance (gwei)
    pub s: u128,
    /// W: total active balance at t from the view (gwei)
    pub w: u128,
    /// drift inflow (gwei)
    pub inflow: u128,
    /// drift outflow (gwei)
    pub outflow: u128,
    /// Δ = t − V.epoch
    pub delta: u64,
}

/// E-tier churn limits (Electra): returns (activation_exit_churn, balance_churn).
pub fn churn_e(w: u128) -> (u128, u128) {
    let mut bc = core::cmp::max(128 * GWEI_PER_ETH, w / 65_536);
    bc -= bc % GWEI_PER_ETH;
    let ae = core::cmp::min(256 * GWEI_PER_ETH, bc);
    (ae, bc)
}

/// Drift bound (P3-B V1.1 §2.4, E tier): returns (inflow, outflow).
/// `inflow = dep_btc + P_act + Δ·(activation_churn + consolidation_churn)`,
/// `outflow = exit_btc + cons_btc + Δ·(exit_churn + consolidation_churn)`.
pub fn drift_e(view: &View, w: u128, delta: u64) -> R<(u128, u128)> {
    let (ae, bc) = churn_e(w);
    let d = delta as u128;
    let act_churn = ae;
    let exit_churn = ae;
    let cons_churn = bc - ae;
    let inflow = (view.f.dep_btc as u128)
        .checked_add(view.p_act)
        .and_then(|x| x.checked_add(d.checked_mul(act_churn.checked_add(cons_churn)?)?))
        .ok_or(Reject::Threshold)?;
    let outflow = (view.f.exit_btc as u128)
        .checked_add(view.f.cons_btc as u128)
        .and_then(|x| x.checked_add(d.checked_mul(exit_churn.checked_add(cons_churn)?)?))
        .ok_or(Reject::Threshold)?;
    Ok((inflow, outflow))
}

/// `S·10000 ≥ T·(W + inflow) + 10000·outflow` in checked u128 (P-6).
pub fn threshold_holds(s: u128, w: u128, inflow: u128, outflow: u128, t_bps: u16) -> R<bool> {
    let lhs = s.checked_mul(10_000).ok_or(Reject::Threshold)?;
    let rhs = w
        .checked_add(inflow)
        .and_then(|x| x.checked_mul(t_bps as u128))
        .and_then(|x| x.checked_add(outflow.checked_mul(10_000)?))
        .ok_or(Reject::Threshold)?;
    Ok(lhs >= rhs)
}

/// Verify one link `src → tgt` against `view`. Reads the attestations from the witness.
#[allow(clippy::too_many_arguments)]
pub fn verify_link<S: Source>(
    r: &mut Reader<S>,
    view: &View,
    src: (u64, [u8; 32]),
    tgt: (u64, [u8; 32]),
    fork_version: &[u8; 4],
    gvr: &[u8; 32],
    threshold_bps: u16,
    zh: &Zh,
    mt: &mut dyn crate::run::Meter,
) -> R<LinkOut> {
    let t = tgt.0;
    let delta = t.checked_sub(view.f.epoch).ok_or(Reject::View)?;
    let w = view.w_at(t)?; // enforces 1 ≤ Δ ≤ L_max (P-7)
    let n_v = view.map.len() as u64;
    let domain = attester_domain(fork_version, gvr);

    let n_att = r.u32()? as usize;
    if n_att == 0 {
        return Err(Reject::LinkStructure);
    }
    let mut starts: Vec<usize> = Vec::with_capacity(n_att + 1);
    // capacity = registry length: no reallocation copies for an honest link (each validator attests once)
    let mut flat: Vec<u32> = Vec::with_capacity(n_v as usize);
    let mut leaves: Vec<[u8; 32]> = Vec::with_capacity(n_att);
    let mut msgs: Vec<[u8; 32]> = Vec::with_capacity(n_att);
    let mut sigs = Vec::with_capacity(n_att);
    let mut ibuf = vec![0u8; 8 * 1024];
    for _ in 0..n_att {
        // attesting_indices
        let k = r.u32()? as usize;
        if k == 0 || k > MAX_ATTESTING_INDICES {
            return Err(Reject::AttIndices);
        }
        starts.push(flat.len());
        let mut ir = IndicesRoot::new();
        let mut prev: Option<u64> = None;
        let mut left = k;
        while left > 0 {
            let m = core::cmp::min(left, ibuf.len() / 8);
            let b = &mut ibuf[..m * 8];
            r.fill(b)?;
            for e in b.chunks_exact(8) {
                let mut a = [0u8; 8];
                a.copy_from_slice(e);
                let i = u64::from_le_bytes(a);
                if i >= n_v || prev.is_some_and(|p| i <= p) {
                    return Err(Reject::AttIndices);
                }
                prev = Some(i);
                flat.push(i as u32);
            }
            ir.push_packed(b)?;
            left -= m;
        }
        let idx_root = ir.finish(zh)?;
        // data
        let data = AttData {
            slot: r.u64()?,
            index: r.u64()?,
            beacon_block_root: r.root()?,
            source: (r.u64()?, r.root()?),
            target: (r.u64()?, r.root()?),
        };
        if data.source != src || data.target != tgt || data.slot / SLOTS_PER_EPOCH != t || data.index != 0 {
            return Err(Reject::AttData);
        }
        let sig = r.arr::<96>()?;
        let sig_y = r.arr::<96>()?; // decompression hint, not part of the leaf
        let data_root = data.root(zh);
        let leaf = indexed_attestation_root(&idx_root, &data, &sig, zh);
        if leaves.last().is_some_and(|l| *l >= leaf) {
            return Err(Reject::LeafOrder);
        }
        leaves.push(leaf);
        msgs.push(signing_root(&data_root, &domain));
        sigs.push(decode_signature_with_y(&sig, &sig_y)?);
    }
    starts.push(flat.len());
    mt.mark("link_read_hash_sigdecode");

    // window scan over validator index (bounded by the scanned map's own length)
    let mut bitmap = vec![0u64; (n_v as usize).div_ceil(64)];
    let mut aggs = vec![Acc::new(); n_att];
    let mut cur: Vec<usize> = starts[..n_att].to_vec();
    let mut s: u128 = 0;
    let mut hi = SCAN_WINDOW;
    loop {
        let last = hi >= n_v;
        for a in 0..n_att {
            let end = starts[a + 1];
            let mut c = cur[a];
            let acc = &mut aggs[a];
            while c < end {
                let i = flat[c];
                if !last && (i as u64) >= hi {
                    break;
                }
                // V1.2 P-23: a signer must be in T(V); members inactive at t are zero-weight participants
                let rec = view.get(i).ok_or(Reject::Inactive)?;
                acc.add(&rec.pk);
                let (wi, bi) = ((i >> 6) as usize, i & 63);
                if bitmap[wi] >> bi & 1 == 0 {
                    bitmap[wi] |= 1 << bi;
                    if !rec.slashed && View::active(rec, t) {
                        s += rec.eb as u128;
                    }
                }
                c += 1;
            }
            cur[a] = c;
        }
        if last {
            break;
        }
        hi += SCAN_WINDOW;
    }
    for a in 0..n_att {
        if cur[a] != starts[a + 1] {
            return Err(Reject::AttIndices);
        }
    }

    mt.mark("link_scan_aggregate");
    let mut items: Vec<BatchItem> = Vec::with_capacity(n_att);
    for a in 0..n_att {
        items.push(BatchItem { agg_pk: aggs[a].to_g1()?, msg: msgs[a], sig: sigs[a] });
    }
    batch_verify_m(&items, &fs_seed(&leaves), mt)?;
    mt.mark("link_batch_pairing");

    // V1.1.1 §2.4: drift Δ_d = t − σ(V) (view state epoch); lookahead / switching stay on checkpoint epochs
    let delta_d = t.checked_sub(view.f.state_epoch).ok_or(Reject::View)?;
    let (inflow, outflow) = drift_e(view, w, delta_d)?;
    if !threshold_holds(s, w, inflow, outflow, threshold_bps)? {
        return Err(Reject::Threshold);
    }

    let mut d = Stream::new();
    d.update(LINK_DOMAIN);
    d.update(&src.0.to_be_bytes());
    d.update(&src.1);
    d.update(&tgt.0.to_be_bytes());
    d.update(&tgt.1);
    d.update(&(n_att as u32).to_be_bytes());
    for l in &leaves {
        d.update(l);
    }
    Ok(LinkOut { digest: d.finish(), s, w, inflow, outflow, delta })
}
