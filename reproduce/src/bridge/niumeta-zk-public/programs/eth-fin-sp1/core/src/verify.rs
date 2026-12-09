//! Top level: the P3-B §1.1 statement S1–S7 for the E tier.

use crate::err::{Error, R};
use crate::link::{self, LinkOut, ViewCtx};
use crate::params::{Params, SLOTS_PER_EPOCH, SLOTS_PER_HISTORICAL_ROOT};
use crate::pv::{Pv, PV_LEN};
use crate::sha::Sha256;
use crate::ssz::{self, Header, Zh, H};
use crate::table::Registry;
use crate::wire::{self, Rd};
use alloc::vec::Vec;

/// BeaconState (Electra 37 / Fulu 38 fields; depth 6) field indices used here.
pub const F_GVR: usize = 1;
pub const F_SLOT: usize = 2;
pub const F_FORK: usize = 3;
pub const F_BLOCK_ROOTS: usize = 5;
pub const F_VALIDATORS: usize = 11;
pub const F_DEPOSIT_BTC: usize = 29;
pub const F_EXIT_BTC: usize = 30;
pub const F_CONSOLIDATION_BTC: usize = 32;
/// BeaconBlockBody (E tier, 13 fields → 16): `execution_payload` index 9 ⇒ gindex 25 (P3-B §2.7).
pub const BODY_DEPTH: usize = 4;
pub const BODY_EXECUTION_PAYLOAD: u64 = 9;
/// ExecutionPayload (Deneb+, 17 fields → 32): state_root 2, block_number 6, block_hash 12 ⇒ gindex 802 / 806 / 812.
pub const PAYLOAD_STATE_ROOT: usize = 2;
pub const PAYLOAD_BLOCK_NUMBER: usize = 6;
pub const PAYLOAD_BLOCK_HASH: usize = 12;

/// An opened checkpoint (§2.7.1): header(K.root) and the 64 state field chunks under header.state_root.
pub struct Opened {
    pub header: Header,
    pub fields: [H; 64],
}

/// Registry-related fields of an opened **view** (§2.7.1 item 3).
pub struct ViewFields {
    pub n: u64,
    pub r: H,
    pub deposit_btc: u64,
    pub exit_btc: u64,
    pub cons_btc: u64,
}

/// P-17: a uint64 leaf must be the canonical SSZ serialization (high 24 bytes zero).
fn leaf_u64(c: &H) -> R<u64> {
    if c[8..].iter().any(|&b| b != 0) {
        return Err(Error::Opening);
    }
    Ok(u64::from_le_bytes(c[..8].try_into().unwrap()))
}

fn read_header(r: &mut Rd) -> R<Header> {
    Ok(Header { slot: r.u64()?, proposer_index: r.u64()?, parent_root: r.h()?, state_root: r.h()?, body_root: r.h()? })
}

/// P-21: checkpoint / target epochs < 2^58.
pub const EPOCH_LIMIT: u64 = 1 << 58;

/// §2.7.1 items 1, 2, 4 for an opened checkpoint K (exactly these checks):
/// header root == K.root; header.slot ≤ start_slot(K.epoch); state root; state.slot == header.slot;
/// gvr == P.gvr; fork.current_version == F(epoch(header.slot)).version (F must be an E-tier entry).
fn open_checkpoint(r: &mut Rd, k: (u64, H), p: &Params, zh: &Zh) -> R<Opened> {
    let header = read_header(r)?;
    if ssz::htr_header(&header, zh) != k.1 {
        return Err(Error::Opening);
    }
    if header.slot > k.0 * SLOTS_PER_EPOCH {
        return Err(Error::Opening);
    }
    let raw = r.take(64 * 32)?;
    let mut fields = [ssz::Z; 64];
    for (i, c) in raw.chunks_exact(32).enumerate() {
        fields[i].copy_from_slice(c);
    }
    let mut tmp = fields;
    if ssz::merkle_pow2(&mut tmp) != header.state_root {
        return Err(Error::Opening);
    }
    if leaf_u64(&fields[F_SLOT])? != header.slot {
        return Err(Error::Opening);
    }
    let prev_v = *r.arr::<4>()?;
    let cur_v = *r.arr::<4>()?;
    let fork_epoch = r.u64()?;
    if ssz::htr_fork(&prev_v, &cur_v, fork_epoch) != fields[F_FORK] {
        return Err(Error::Opening);
    }
    if fields[F_GVR] != p.gvr || p.fork_e(header.slot / SLOTS_PER_EPOCH)?.version != cur_v {
        return Err(Error::NetworkCrossCheck);
    }
    Ok(Opened { header, fields })
}

/// §2.7.1 item 3 for a view: `validators` (R, and n via the length mix-in: witness gives the data root ρ and n)
/// and the three `*_balance_to_consume` leaves. n ≤ 2^32 − 1 (P-21).
fn open_view_fields(r: &mut Rd, o: &Opened) -> R<ViewFields> {
    let rho = r.h()?;
    let n = r.u64()?;
    let rr = o.fields[F_VALIDATORS];
    if ssz::mix_len(&rho, n) != rr {
        return Err(Error::Opening);
    }
    if n > crate::table::MAX_N {
        return Err(Error::Table);
    }
    Ok(ViewFields {
        n,
        r: rr,
        deposit_btc: leaf_u64(&o.fields[F_DEPOSIT_BTC])?,
        exit_btc: leaf_u64(&o.fields[F_EXIT_BTC])?,
        cons_btc: leaf_u64(&o.fields[F_CONSOLIDATION_BTC])?,
    })
}

/// seg(a, b) (§2.1.4, V1.1.1): a.root == b.root (same block; no block_roots opened, no slot window) ∨
/// (start_slot(a.epoch) < header(b).slot ≤ start_slot(a.epoch) + 8192 ∧
///  v(b).block_roots[start_slot(a.epoch) mod 8192] == a.root (13-level branch from the witness)).
fn seg(r: &mut Rd, a: (u64, H), b_root: &H, b: &Opened) -> R<()> {
    if a.1 == *b_root {
        return Ok(());
    }
    let sa = a.0 * SLOTS_PER_EPOCH; // a.epoch < 2^58 ⇒ no overflow
    let sb = b.header.slot;
    if !(sa < sb && sb <= sa + SLOTS_PER_HISTORICAL_ROOT) {
        return Err(Error::Ancestry);
    }
    let br = r.take(13 * 32)?;
    let branch: Vec<H> = br.chunks_exact(32).map(|c| c.try_into().unwrap()).collect();
    if ssz::branch_root(&a.1, sa % SLOTS_PER_HISTORICAL_ROOT, &branch) != b.fields[F_BLOCK_ROOTS] {
        return Err(Error::Ancestry);
    }
    Ok(())
}

use crate::mark;

/// What the view rule demands before verifying the next link.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum ViewStep {
    Keep,
    SwitchTo((u64, H)),
}

/// View-age bound A_VIEW (P3-B V1.2 §2.1.2, E tier; a guest-version constant, not part of the network params).
pub const A_VIEW: u64 = 6;

/// **The view rule (P3-B V1.2 §2.1.2) — the single place that decides views.** Before link j with target epoch
/// `k_epoch`, current view epoch `view_epoch`, view state epoch σ(V) = `view_sigma`, proven-final set Φ (`phi`):
/// 1. age = k_epoch − σ(V) ≤ A_VIEW ⇒ keep (switching is not allowed);
/// 2. else V* := the element of Φ with the largest epoch; V*.epoch > V.epoch ⇒ switch to V* (mandatory);
///    otherwise keep (no newer final checkpoint).
/// The hard bound `k_epoch − V_j.epoch ≤ L_max` is checked per link afterwards (`link::verify_link`, `Lookahead`).
pub fn view_rule(view_epoch: u64, view_sigma: u64, k_epoch: u64, phi: &[(u64, H)]) -> ViewStep {
    if k_epoch - view_sigma <= A_VIEW {
        return ViewStep::Keep;
    }
    match phi.iter().max_by_key(|x| x.0) {
        Some(v) if v.0 > view_epoch => ViewStep::SwitchTo(*v),
        _ => ViewStep::Keep,
    }
}

/// Verify a witness and return the 434-byte PV (P3-B V1.2.2 §3.1). Any error ⇒ reject.
///
/// `reimb_recipient` (V1.2.2, feature 201) is a separate private input that is only **echoed** at PV 402..434: it takes
/// no part in any check or in any other PV field, so the accept set and the 402 B prefix do not depend on it.
pub fn verify(input: &[u8], reimb_recipient: &[u8; 32]) -> R<[u8; PV_LEN]> {
    let zh = Zh::new();
    let mut r = Rd::new(input);
    if r.take(8)? != wire::MAGIC {
        return Err(Error::Wire);
    }
    let p = Params::read(&mut r)?;
    // w1: job header
    let mode = r.u8()?;
    let c0 = (r.u64()?, r.h()?);
    if c0.0 >= EPOCH_LIMIT {
        return Err(Error::Arith);
    }
    let prev_fork = p.fork_e(c0.0)?.version;
    let v_init = match mode {
        wire::REG_INCREMENTAL => {
            let v = (r.u64()?, r.h()?);
            if v.0 >= c0.0 {
                return Err(Error::ViewRule); // §2.1.1: table mode requires V_init.epoch < C0.epoch
            }
            v
        }
        wire::REG_REBIND => c0,
        _ => return Err(Error::Wire),
    };

    // ── S1: open v(V_init), read / rebuild T(V_init) ──
    mark("view0", true);
    let mut opened = open_checkpoint(&mut r, v_init, &p, &zh)?;
    let mut vf = open_view_fields(&mut r, &opened)?;
    let reg0 = if mode == wire::REG_REBIND {
        Registry::rebind(&mut r, v_init.0, v_init.1, vf.n, vf.r, &zh)?
    } else {
        Registry::read_table(&mut r, v_init.0, v_init.1, vf.n, vf.r)?
    };
    let prev_acc: H = if mode == wire::REG_REBIND { [0u8; 32] } else { reg0.acc.ok_or(Error::Table)? };
    mark("view0", false);
    let mut reg = reg0;

    // Φ (§2.1.1)
    let mut phi: Vec<(u64, H)> = alloc::vec![v_init];
    if v_init != c0 {
        phi.push(c0);
    }
    let mut spine_prev = c0; // §2.1.4 ancestry spine
    let mut head = c0;
    let mut links: Vec<LinkOut> = Vec::new();
    let mut max_delta: u64 = 0;
    let mut look: Option<(Vec<u32>, Vec<u128>, u128)> = None;

    let nlinks = r.u32()?;
    if nlinks < 2 {
        return Err(Error::Finality); // m ≥ 1
    }
    for j in 1..=nlinks {
        let tgt = (r.u64()?, r.h()?);
        if tgt.0 <= head.0 {
            return Err(Error::LinkChain);
        }
        if tgt.0 >= EPOCH_LIMIT {
            return Err(Error::Arith);
        }
        // §2.1.2: the rule decides; the witness only says whether it carries transition content, and must agree
        let step = view_rule(reg.epoch, opened.header.slot / SLOTS_PER_EPOCH, tgt.0, &phi);
        let has_trans = r.u8()?;
        match (step, has_trans) {
            (ViewStep::Keep, 0) => {}
            (ViewStep::SwitchTo(vb), 1) => {
                mark("switch", true);
                let va = (reg.epoch, reg.root);
                let ob = open_checkpoint(&mut r, vb, &p, &zh)?;
                let vfb = open_view_fields(&mut r, &ob)?;
                seg(&mut r, va, &vb.1, &ob)?;
                if vb.0 > c0.0 {
                    if spine_prev != va {
                        seg(&mut r, spine_prev, &vb.1, &ob)?;
                    }
                    spine_prev = vb;
                }
                let regb = reg.diff(&mut r, vb.0, vb.1, vfb.n, vfb.r)?;
                mark("switch", false);
                reg = regb;
                opened = ob;
                vf = vfb;
                look = None;
            }
            _ => return Err(Error::ViewRule),
        }
        if look.is_none() {
            mark("view_lookup", true);
            look = Some((reg.positions(), reg.w_window(p.l_max), reg.p_act()));
            mark("view_lookup", false);
        }
        let (pos, w, p_act) = look.as_ref().unwrap();
        let c = ViewCtx {
            reg: &reg,
            pos,
            w,
            deposit_btc: vf.deposit_btc,
            exit_btc: vf.exit_btc,
            cons_btc: vf.cons_btc,
            p_act: *p_act,
            // σ(V) = epoch(header(V.root).slot) (§2.4 V1.1.1: drift Δ_d = t − σ(V))
            sigma: opened.header.slot / SLOTS_PER_EPOCH,
        };
        mark("link", true);
        crate::mark_idx("link_", j, true);
        let lo = link::verify_link(&mut r, &p, &c, head, tgt, &zh)?;
        crate::mark_idx("link_", j, false);
        mark("link", false);
        max_delta = max_delta.max(lo.delta);
        links.push(lo);
        // §2.1.1: after link j ≥ 2 with K_j.epoch == K_{j−1}.epoch + 1, K_{j−1} joins Φ (1-finality)
        if j >= 2 && tgt.0 == head.0 + 1 && !phi.contains(&head) {
            phi.push(head);
        }
        if j < nlinks {
            head = tgt;
        } else {
            // ── S3: last link K_m → K_m+1 must be consecutive; C1 := K_m ──
            if tgt.0 != head.0 + 1 {
                return Err(Error::Finality);
            }
        }
    }
    let c1 = head;

    // ── C1 opening (§2.7.1), spine segment to C1 (§2.1.4), S6 execution block (E tier, §2.6) ──
    let o1 = open_checkpoint(&mut r, c1, &p, &zh)?;
    seg(&mut r, spine_prev, &c1.1, &o1)?;
    let h1 = o1.header;
    let pf = r.take(32 * 32)?;
    let mut pfields: Vec<H> = pf.chunks_exact(32).map(|c| c.try_into().unwrap()).collect();
    let state_root_el = pfields[PAYLOAD_STATE_ROOT];
    let block_hash = pfields[PAYLOAD_BLOCK_HASH];
    let block_number = leaf_u64(&pfields[PAYLOAD_BLOCK_NUMBER]).map_err(|_| Error::Execution)?;
    let payload_root = ssz::merkle_pow2(&mut pfields);
    let bb = r.take(BODY_DEPTH * 32)?;
    let bbranch: Vec<H> = bb.chunks_exact(32).map(|c| c.try_into().unwrap()).collect();
    if ssz::branch_root(&payload_root, BODY_EXECUTION_PAYLOAD, &bbranch) != h1.body_root {
        return Err(Error::Execution);
    }
    if !r.done() {
        return Err(Error::Wire);
    }

    // ── S5: A1 = A(last view), hashed once here ──
    mark("a1", true);
    let a1 = reg.accumulator()?;
    mark("a1", false);

    // ── S7: attestation set commitment ──
    let mut hs = Sha256::new();
    hs.update(b"NiuMeta_EthAttSet_v1");
    hs.update(&(links.len() as u32).to_be_bytes());
    for l in &links {
        hs.update(&l.digest);
    }
    let att_set = hs.finalize();

    let fin = links.last().unwrap();
    let to_u64 = |x: u128| u64::try_from(x).map_err(|_| Error::Threshold);
    let pv = Pv {
        genesis_validators_root: p.gvr,
        prev_checkpoint_epoch: c0.0,
        prev_checkpoint_root: c0.1,
        new_checkpoint_epoch: c1.0,
        new_checkpoint_root: c1.1,
        exec_block_number: block_number,
        exec_block_hash: block_hash,
        exec_state_root: state_root_el,
        attestation_set_commitment: att_set,
        fork_version: p.fork_e(c1.0)?.version,
        threshold_bps: p.threshold_bps,
        participating_balance_gwei: to_u64(fin.s)?,
        total_active_balance_gwei: to_u64(fin.w)?,
        prev_registry_accumulator: prev_acc,
        new_registry_accumulator: a1,
        new_beacon_state_root: h1.state_root,
        new_checkpoint_block_slot: h1.slot,
        network_params_digest: p.digest,
        prev_fork_version: prev_fork,
        links_verified: u32::try_from(links.len()).map_err(|_| Error::Finality)?,
        max_lookahead_used: u16::try_from(max_delta).map_err(|_| Error::Lookahead)?,
        finality_rule: 1,
        drift_inflow_gwei: to_u64(fin.inflow)?,
        drift_outflow_gwei: to_u64(fin.outflow)?,
        reimb_recipient: *reimb_recipient,
    };
    Ok(pv.encode())
}

