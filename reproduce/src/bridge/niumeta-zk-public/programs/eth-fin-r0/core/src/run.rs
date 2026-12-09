//! The proof statement (P3-B §1.1 S1..S7) over one witness stream. Returns the PV or the first rejection.
//!
//! Witness layout (this implementation's own encoding of the V1.1 §5.4 semantic witness; integers little-endian):
//! ```text
//! magic "NMEFR0W2"
//! params            gvr[32] T:u16 L_max:u16 F:u8 {version[4] epoch:u64 profile:u8}×F                 (w2)
//! C0                epoch:u64 root[32]                                                               (w1)
//! mode:u8           0 = rebind (V_init := C0), 1 = table ‖ V_init epoch:u64 root[32]                   (w1)
//! open(V_init)      checkpoint opening with registry fields (`read_open`)                            (w3)
//! registry          rebind: n × {SSZ Validator[121] (‖ y[48] if member)} · table: |T|:u64 ‖ |T| × rec[129] (w3)
//! links:u32         m+1 ≥ 2
//! per link j        target epoch:u64 root[32] (w4) ‖ transfer:u8 (0 | 1 ‖ open(V*) ‖ diff) (w6) ‖ attestations (w5)
//!                   (n:u32, per attestation: k:u32 ‖ k×u64 indices ‖ data[128] ‖ sig[96] ‖ sig_y[96] hint)
//! open(C1)          checkpoint opening without registry fields (w7, w8)
//! exec proof        state_root[32] number:u64 hash[32] helpers (w7)
//! end of stream
//! ```
//! The guest input is `reimb_recipient[32] ‖ witness` ([`run_guest`]): the recipient is read first, outside the
//! statement, and only echoed into PV offsets 402..434 (P3-B V1.2.2 §3.1); the witness above is unchanged.
//! The transfer flag is pure encoding: the guest derives whether a transfer happens and its target (§2.1.2) and
//! rejects a flag that disagrees (“条目数与推出的转移次数不等 ⇒ 拒”).

use crate::input::{Reader, Source};
use crate::link::{verify_link, LinkOut};
use crate::params::Params;
use crate::pv::{with_reimb_recipient, Pv, FINALITY_RULE_ONE, PV_BASE_LEN, PV_LEN, REIMB_RECIPIENT_LEN};
use crate::sha::Stream;
use crate::ssz::{
    body_g, chunk_u64, fork_root, mix_len, multiproof_root, state_g, sub_gindex, Header, Zh, SLOTS_PER_EPOCH,
};
use crate::viewpolicy::{segment, transfer_before_link, Cp, Phi};
use crate::table::{diff, read_table, rebind, view_acc, RegistryFacts};
use crate::{Reject, R};
use alloc::vec::Vec;

/// Witness magic.
pub const MAGIC: &[u8; 8] = b"NMEFR0W2";
/// Attestation-set commitment domain (P3-B §1.5).
pub const ATT_SET_DOMAIN: &[u8] = b"NiuMeta_EthAttSet_v1";
/// P-21: checkpoint / target epochs must be < 2^58.
pub const EPOCH_LIMIT: u64 = 1 << 58;

fn read_header<S: Source>(r: &mut Reader<S>) -> R<Header> {
    Ok(Header {
        slot: r.u64()?,
        proposer_index: r.u64()?,
        parent_root: r.root()?,
        state_root: r.root()?,
        body_root: r.root()?,
    })
}

fn read_helpers<S: Source>(r: &mut Reader<S>) -> R<Vec<[u8; 32]>> {
    let n = r.u32()? as usize;
    if n > 4096 {
        return Err(Reject::Proof);
    }
    let mut h = Vec::with_capacity(n);
    for _ in 0..n {
        h.push(r.root()?);
    }
    Ok(h)
}

/// Opening of checkpoint `cp` (P3-B V1.1 §2.7.1): header root == `cp.root`; `header.slot ≤ start_slot(cp.epoch)`;
/// state (root `header.state_root`) opened at slot (66, == header.slot), genesis_validators_root (65, == P.gvr),
/// fork (67, `current_version == F(epoch(header.slot)).version`, profile E; previous_version / epoch are only leaf
/// material, not checked); with `registry`, also validators (75, n and R) and the three `*_balance_to_consume`;
/// and for every ancestor `a` in `ancs`: segment `seg(a, cp)` = `start_slot(a) < header.slot ≤ start_slot(a)+8192`
/// and `block_roots[start_slot(a) mod 8192] == a.root` (§2.1.4).
///
/// Witness: header (slot, proposer, parent[32], state_root[32], body_root[32]) ‖ fork.previous_version[4] ‖
/// fork.epoch:u64 ‖ [registry: n:u64 ‖ data_root[32] ‖ dep:u64 ‖ exit:u64 ‖ cons:u64] ‖ helpers.
pub fn read_open<S: Source>(
    r: &mut Reader<S>,
    p: &Params,
    cp: (u64, [u8; 32]),
    ancs: &[(u64, [u8; 32])],
    registry: bool,
    zh: &Zh,
) -> R<(Header, Option<RegistryFacts>)> {
    let h = read_header(r)?;
    if h.root(zh) != cp.1 {
        return Err(Reject::HeaderRoot);
    }
    if h.slot > cp.0.checked_mul(SLOTS_PER_EPOCH).ok_or(Reject::HeaderSlot)? {
        return Err(Reject::HeaderSlot);
    }
    let fork_prev = r.arr::<4>()?;
    let fork_epoch = r.u64()?;
    let reg = if registry {
        Some((r.u64()?, r.root()?, r.u64()?, r.u64()?, r.u64()?))
    } else {
        None
    };
    let helpers = read_helpers(r)?;
    let cur_version = p.fork_e(h.slot / SLOTS_PER_EPOCH)?.version;
    let mut leaves: Vec<(u64, [u8; 32])> = Vec::with_capacity(10);
    for &a in ancs {
        let Some(start) = segment(a, &cp.1, h.slot)? else { continue }; // same root: seg holds, nothing opened
        let ar = a.1;
        let g = sub_gindex(state_g::BLOCK_ROOTS, 13, start % state_g::SLOTS_PER_HISTORICAL_ROOT);
        if leaves.iter().any(|l| l.0 == g) {
            continue; // same pair counted once (§2.1.4)
        }
        leaves.push((g, ar));
    }
    leaves.sort_unstable_by(|a, b| b.0.cmp(&a.0));
    if let Some((n, data_root, dep, exit, cons)) = reg {
        leaves.push((state_g::CONSOLIDATION_BTC, chunk_u64(cons)));
        leaves.push((state_g::EXIT_BTC, chunk_u64(exit)));
        leaves.push((state_g::DEPOSIT_BTC, chunk_u64(dep)));
        leaves.push((state_g::VALIDATORS, mix_len(&data_root, n)));
    }
    leaves.push((state_g::FORK, fork_root(&fork_prev, &cur_version, fork_epoch)));
    leaves.push((state_g::SLOT, chunk_u64(h.slot)));
    leaves.push((state_g::GVR, p.gvr));
    if multiproof_root(&leaves, &helpers)? != h.state_root {
        return Err(if ancs.iter().all(|a| a.1 == cp.1) { Reject::Proof } else { Reject::Descendant });
    }
    let f = reg.map(|(n, data_root, dep_btc, exit_btc, cons_btc)| RegistryFacts {
        epoch: cp.0,
        root: cp.1,
        n,
        data_root,
        dep_btc,
        exit_btc,
        cons_btc,
        state_epoch: h.slot / SLOTS_PER_EPOCH,
    });
    Ok((h, f))
}

/// E-tier execution-layer extraction (S6) from the C1 block body.
fn read_exec<S: Source>(r: &mut Reader<S>, body_root: &[u8; 32]) -> R<(u64, [u8; 32], [u8; 32])> {
    let state_root = r.root()?;
    let number = r.u64()?;
    let hash = r.root()?;
    let helpers = read_helpers(r)?;
    let leaves = [
        (body_g::EXEC_BLOCK_HASH, hash),
        (body_g::EXEC_BLOCK_NUMBER, chunk_u64(number)),
        (body_g::EXEC_STATE_ROOT, state_root),
    ];
    if multiproof_root(&leaves, &helpers)? != *body_root {
        return Err(Reject::Exec);
    }
    Ok((number, hash, state_root))
}

fn to_u64(x: u128) -> R<u64> {
    u64::try_from(x).map_err(|_| Reject::Threshold)
}

/// Phase meter (profiling only: the guest logs cycle counts; it never influences any decision or output).
pub trait Meter {
    /// Mark the end of a phase.
    fn mark(&mut self, tag: &str);
}

/// No-op meter.
pub struct NoMeter;
impl Meter for NoMeter {
    fn mark(&mut self, _tag: &str) {}
}

/// Evaluate the statement over a witness; `Ok(pv[0..402])` iff S1..S7 hold.
pub fn run<S: Source>(src: S) -> R<[u8; PV_BASE_LEN]> {
    run_metered(src, &mut NoMeter)
}

/// Guest input `reimb_recipient[32] ‖ witness` → the full 434-byte PV. The recipient is read before the statement
/// and never reaches it: bytes 0..402 are exactly [`run_metered`] over the witness, bytes 402..434 the recipient
/// verbatim (P3-B V1.2.2 §3.1; feature 201). Too short an input ⇒ [`Reject::Input`].
pub fn run_guest<S: Source>(mut src: S, mt: &mut dyn Meter) -> R<[u8; PV_LEN]> {
    let mut recipient = [0u8; REIMB_RECIPIENT_LEN];
    src.read_exact(&mut recipient)?;
    let base = run_metered(src, mt)?;
    Ok(with_reimb_recipient(&base, &recipient))
}

/// [`run`] with phase marks.
pub fn run_metered<S: Source>(src: S, mt: &mut dyn Meter) -> R<[u8; PV_BASE_LEN]> {
    let zh = Zh::new();
    let mut r = Reader::new(src);
    if &r.arr::<8>()? != MAGIC {
        return Err(Reject::Input);
    }
    let p = Params::read(&mut r)?;
    let c0 = (r.u64()?, r.root()?);
    if c0.0 >= EPOCH_LIMIT {
        return Err(Reject::LinkStructure);
    }
    let prev_fork_version = p.fork_e(c0.0)?.version;
    let mode = r.u8()?;
    // S1: initial view
    let (v_init, mut view, prev_acc) = match mode {
        0 => {
            let (_h, f) = read_open(&mut r, &p, c0, &[], true, &zh)?;
            let f = f.ok_or(Reject::Input)?;
            (c0, rebind(&mut r, f, p.l_max, &zh)?, [0u8; 32])
        }
        1 => {
            let vi = (r.u64()?, r.root()?);
            if vi.0 >= c0.0 {
                return Err(Reject::View);
            }
            let (_h, f) = read_open(&mut r, &p, vi, &[], true, &zh)?;
            let (v, a) = read_table(&mut r, f.ok_or(Reject::Input)?, p.l_max, &zh)?;
            (vi, v, a)
        }
        _ => return Err(Reject::Mode),
    };
    mt.mark("registry_init");

    // S2 / S3 / S4: link chain under the guest-enforced view rule
    let n_links = r.u32()?;
    if n_links < 2 {
        return Err(Reject::LinkStructure);
    }
    let mut phi = Phi::new(v_init, c0);
    let mut cur: Cp = v_init;
    let mut spine_last: Cp = c0;
    let mut transfers = 0u32;
    let mut ks: Vec<Cp> = Vec::with_capacity(n_links as usize + 1);
    ks.push(c0);
    let mut outs: Vec<LinkOut> = Vec::with_capacity(n_links as usize);
    let mut max_delta = 0u64;
    for j in 1..=n_links as usize {
        let tgt = (r.u64()?, r.root()?);
        let src = ks[j - 1];
        if tgt.0 <= src.0 || tgt.0 >= EPOCH_LIMIT {
            return Err(Reject::LinkStructure);
        }
        let decided = transfer_before_link(&phi, cur, view.f.state_epoch, tgt.0);
        let flag = r.u8()?;
        match (decided, flag) {
            (None, 0) => {}
            (Some(vs), 1) => {
                // seg(V_a, V_b) and, when V_b is on the spine (epoch > C0), seg(previous spine item, V_b)
                let mut ancs: Vec<Cp> = alloc::vec![cur];
                if vs.0 > c0.0 && spine_last != cur {
                    ancs.push(spine_last);
                }
                let (_h, f) = read_open(&mut r, &p, vs, &ancs, true, &zh)?;
                view = diff(&mut r, &view, f.ok_or(Reject::Input)?, p.l_max, &zh)?;
                cur = vs;
                if vs.0 > c0.0 {
                    spine_last = vs;
                }
                transfers += 1;
                mt.mark("view_transfer");
            }
            (_, 0) | (_, 1) => return Err(Reject::View),
            _ => return Err(Reject::Input),
        }
        let fv = p.fork_e(tgt.0)?.version;
        let out = verify_link(&mut r, &view, src, tgt, &fv, &p.gvr, p.threshold_bps, &zh, mt)?;
        for x in [out.s, out.w, out.inflow, out.outflow] {
            to_u64(x)?;
        }
        max_delta = max_delta.max(out.delta);
        phi.after_link(j, src, tgt);
        ks.push(tgt);
        outs.push(out);
    }
    let m = n_links as usize - 1;
    if ks[m + 1].0 != ks[m].0 + 1 {
        return Err(Reject::LinkStructure);
    }
    let c1 = ks[m];
    let fin_out = outs[m];

    // S4 + S6: C1 opening (spine segment from the last spine item), execution block
    let (h1, _) = read_open(&mut r, &p, c1, &[spine_last], false, &zh)?;
    let (exec_number, exec_hash, exec_state_root) = read_exec(&mut r, &h1.body_root)?;
    mt.mark("c1_open_exec");
    r.end()?;

    // S5: A1 = A(last view); no transfer in a table-mode proof ⇒ A1 = A0 (already recomputed)
    let a1 = if transfers == 0 && mode == 1 { prev_acc } else { view_acc(&view, &zh)? };
    mt.mark("acc_a1");

    // S7: attestation set commitment
    let mut s = Stream::new();
    s.update(ATT_SET_DOMAIN);
    s.update(&n_links.to_be_bytes());
    for o in &outs {
        s.update(&o.digest);
    }
    let asc = s.finish();

    let pv = Pv {
        genesis_validators_root: p.gvr,
        prev_checkpoint_epoch: c0.0,
        prev_checkpoint_root: c0.1,
        new_checkpoint_epoch: c1.0,
        new_checkpoint_root: c1.1,
        exec_block_number: exec_number,
        exec_block_hash: exec_hash,
        exec_state_root,
        attestation_set_commitment: asc,
        fork_version: p.fork_e(c1.0)?.version,
        threshold_bps: p.threshold_bps,
        participating_balance_gwei: to_u64(fin_out.s)?,
        total_active_balance_gwei: to_u64(fin_out.w)?,
        prev_registry_accumulator: prev_acc,
        new_registry_accumulator: a1,
        new_beacon_state_root: h1.state_root,
        new_checkpoint_block_slot: h1.slot,
        network_params_digest: p.digest(),
        prev_fork_version,
        links_verified: n_links,
        max_lookahead_used: u16::try_from(max_delta).map_err(|_| Reject::View)?,
        finality_rule: FINALITY_RULE_ONE,
        drift_inflow_gwei: to_u64(fin_out.inflow)?,
        drift_outflow_gwei: to_u64(fin_out.outflow)?,
    };
    Ok(pv.encode())
}
