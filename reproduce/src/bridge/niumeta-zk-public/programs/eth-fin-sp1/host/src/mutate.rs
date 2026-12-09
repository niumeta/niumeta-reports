//! Real-data negative matrix (P3-B V1.1 §4.3 item 3 incl. the V1.1 additions that can be expressed on real data;
//! the rest are synthetic tests in `tests.rs`). Each case mutates the honest semantic witness; expected outcome is a
//! guest rejection or an "L3 reject" (guest accepts but `prev_registry_accumulator ≠ committed head A`).

use crate::builder::{self, Job, Mode};
use crate::model::*;
use eth_fin_sp1_core::Error;
use std::path::PathBuf;

pub enum Expect {
    Guest(&'static [Error]),
    L3AccMismatch,
}

pub fn cases(base: &WitM) -> Vec<(&'static str, WitM, Expect)> {
    use Error as E;
    let mut v: Vec<(&'static str, WitM, Expect)> = Vec::new();
    let l0 = 0usize;
    let ti = base.links.iter().position(|l| l.trans.is_some()).expect("base must contain a transition");
    let with_att = |f: &dyn Fn(&mut Vec<AttM>)| {
        let mut w = base.clone();
        f(&mut w.links[l0].atts);
        w
    };
    let with_tr = |f: &dyn Fn(&mut TransM)| {
        let mut w = base.clone();
        f(w.links[ti].trans.as_mut().unwrap());
        w
    };
    v.push(("sig_bitflip", with_att(&|a| a[0].sig[50] ^= 0x01), Expect::Guest(&[E::Signature, E::BatchVerify])));
    v.push(("sig_C_flag_cleared (§2.5.1a C=0)", with_att(&|a| a[0].sig[0] &= 0x7f), Expect::Guest(&[E::Signature, E::LeafOrder])));
    v.push(("sig_infinity_canonical (I=1)", with_att(&|a| { a[0].sig = [0; 96]; a[0].sig[0] = 0xc0; }), Expect::Guest(&[E::Signature, E::LeafOrder])));
    v.push(("sig_infinity_noncanonical (I=1, x≠0)", with_att(&|a| a[0].sig[0] |= 0x40), Expect::Guest(&[E::Signature, E::LeafOrder])));
    v.push(("sig_x_ge_p", with_att(&|a| { let f = a[0].sig[0] & 0xe0; a[0].sig[..48].copy_from_slice(&eth_fin_sp1_core::bls::P_BE); a[0].sig[0] |= f; }), Expect::Guest(&[E::Signature, E::LeafOrder])));
    v.push(("sig_swap_two", with_att(&|a| { let s = a[0].sig; a[0].sig = a[1].sig; a[1].sig = s; }), Expect::Guest(&[E::BatchVerify, E::LeafOrder])));
    v.push(("dup_attestation (ZKA-01)", with_att(&|a| { let x = a[0].clone(); a.insert(1, x); }), Expect::Guest(&[E::LeafOrder])));
    v.push(("add_signer (ZKA-02)", with_att(&|a| {
        let extra = (0..).map(|k| a[0].idx[0] + 1 + k).find(|i| !a[0].idx.contains(i)).unwrap();
        a[0].idx.push(extra); a[0].idx.sort();
    }), Expect::Guest(&[E::BatchVerify, E::LeafOrder, E::AttIndices])));
    v.push(("drop_signer", with_att(&|a| { a[0].idx.pop(); }), Expect::Guest(&[E::BatchVerify, E::LeafOrder])));
    v.push(("indices_unsorted", with_att(&|a| { let n = a[0].idx.len(); a[0].idx.swap(0, n - 1); }), Expect::Guest(&[E::AttIndices, E::LeafOrder])));
    v.push(("index_out_of_range", with_att(&|a| { a[0].idx.push(u32::MAX as u64 - 1); }), Expect::Guest(&[E::AttIndices, E::LeafOrder])));
    v.push(("wrong_source_root", with_att(&|a| a[0].data[60] ^= 1), Expect::Guest(&[E::AttData])));
    v.push(("wrong_target_root", with_att(&|a| a[0].data[100] ^= 1), Expect::Guest(&[E::AttData])));
    v.push(("slot_not_in_target_epoch (ZKA-03)", with_att(&|a| { let s = u64::from_le_bytes(a[0].data[0..8].try_into().unwrap()) + 32; a[0].data[0..8].copy_from_slice(&s.to_le_bytes()); }), Expect::Guest(&[E::AttData])));
    v.push(("committee_index_nonzero", with_att(&|a| a[0].data[8] = 1), Expect::Guest(&[E::AttData])));
    v.push(("leaf_order_reversed", with_att(&|a| a.reverse()), Expect::Guest(&[E::LeafOrder])));
    v.push(("prefix_shortened_below_threshold", with_att(&|a| { a.pop(); }), Expect::Guest(&[E::Threshold])));
    v.push(("no_attestations", with_att(&|a| a.clear()), Expect::Guest(&[E::Threshold])));
    {
        let mut w = base.clone();
        w.params.forks[1].0 = [6, 0, 0, 1];
        v.push(("wrong_fork_version (P-11)", w, Expect::Guest(&[E::NetworkCrossCheck])));
    }
    {
        let mut w = base.clone();
        w.params.gvr[0] ^= 1;
        v.push(("wrong_gvr (P-11)", w, Expect::Guest(&[E::NetworkCrossCheck])));
    }
    {
        let mut w = base.clone();
        w.params.t_bps = 10_000;
        v.push(("threshold_100pct", w, Expect::Guest(&[E::Threshold])));
    }
    {
        let mut w = base.clone();
        w.params.t_bps = 6666;
        v.push(("threshold_le_2/3", w, Expect::Guest(&[E::Params])));
    }
    {
        let mut w = base.clone();
        w.params.forks.push(([7, 0, 0, 0], 1, 2));
        v.push(("fork_schedule_not_ascending", w, Expect::Guest(&[E::Params])));
    }
    {
        let mut w = base.clone();
        w.params.forks[1].2 = 3;
        v.push(("unknown_profile", w, Expect::Guest(&[E::Params])));
    }
    {
        let mut w = base.clone();
        w.params.forks.push(([7, 0, 0, 0], base.c0.0 + 1, 2));
        v.push(("gloas_profile_in_range (E-only guest)", w, Expect::Guest(&[E::ForkUnsupported, E::NetworkCrossCheck])));
    }
    {
        let mut w = base.clone();
        w.view0.fields[12][0] ^= 1;
        v.push(("view0_state_field_tamper", w, Expect::Guest(&[E::Opening])));
    }
    {
        let mut w = base.clone();
        w.view0_v.n += 1;
        v.push(("view0_n_tamper (n only from opening)", w, Expect::Guest(&[E::Opening])));
    }
    {
        let mut w = base.clone();
        w.c0.0 = 1 << 58;
        v.push(("epoch_ge_2^58 (P-21)", w, Expect::Guest(&[E::Arith])));
    }
    {
        let mut w = base.clone();
        if let Some(vi) = &mut w.v_init {
            vi.0 = base.c0.0;
        }
        v.push(("v_init_not_before_c0", w, Expect::Guest(&[E::ViewRule])));
    }
    if let RegM::Table { recs } = &base.reg {
        let signers: std::collections::HashSet<u64> =
            base.links.iter().flat_map(|l| l.atts.iter().flat_map(|x| x.idx.iter().copied())).collect();
        let opened: std::collections::HashSet<u64> =
            base.links.iter().filter_map(|l| l.trans.as_ref()).flat_map(|t| t.ops.iter().map(|o| o.i)).collect();
        let idx = |r: &[u8; 129]| u64::from_be_bytes(r[0..8].try_into().unwrap());
        let pick = (recs.len() / 2..recs.len())
            .find(|&k| !signers.contains(&idx(&recs[k])) && !opened.contains(&idx(&recs[k])))
            .unwrap();
        let tab = |f: &dyn Fn(&mut Vec<[u8; 129]>)| {
            let mut w = base.clone();
            if let RegM::Table { recs } = &mut w.reg {
                f(recs);
            }
            w
        };
        v.push(("h1_table_delete_member (hide)", tab(&|r| { r.remove(pick); }), Expect::L3AccMismatch));
        let e = base.v_init.unwrap().0 + 1;
        v.push(("h2_table_forge_exit", tab(&|r| r[pick][120..128].copy_from_slice(&e.to_be_bytes())), Expect::L3AccMismatch));
        v.push(("h3_table_duplicate", tab(&|r| { let x = r[pick]; r.insert(pick, x); }), Expect::Guest(&[E::Table])));
        let ve = base.v_init.unwrap().0;
        v.push(("h4_table_stale_record", tab(&|r| r[pick][120..128].copy_from_slice(&ve.to_be_bytes())), Expect::Guest(&[E::Table])));
        v.push(("table_slashed_byte_2", tab(&|r| r[pick][128] = 2), Expect::Guest(&[E::Table])));
        v.push(("table_x_ge_p", tab(&|r| r[pick][8..56].copy_from_slice(&eth_fin_sp1_core::bls::P_BE)), Expect::Guest(&[E::Table])));
        v.push(("table_inflate_balance", tab(&|r| r[pick][104..112].copy_from_slice(&(2048u64 * 1_000_000_000).to_be_bytes())), Expect::L3AccMismatch));
        v.push(("table_empty (|T|=0)", tab(&|r| r.clear()), Expect::Guest(&[E::Table])));
    }
    // ── view rule / transitions (§2.1.2, §5.4 w6) ──
    {
        let mut w = base.clone();
        w.links[ti].trans = None;
        v.push(("forced_switch_missing (被迫时不切)", w, Expect::Guest(&[E::ViewRule, E::Wire])));
    }
    {
        let mut w = base.clone();
        let t = base.links[ti].trans.clone();
        let k = (0..base.links.len()).find(|&k| base.links[k].trans.is_none()).unwrap();
        w.links[k].trans = t;
        v.push(("unforced_switch (未被迫时切换)", w, Expect::Guest(&[E::ViewRule])));
    }
    v.push(("transition_extra_branch", with_tr(&|t| { let b = t.branches[0].clone(); t.branches.push(b); }), Expect::Guest(&[E::Wire, E::Ancestry, E::DiffShape, E::Ssz])));
    v.push(("transition_missing_branch", with_tr(&|t| { t.branches.pop(); }), Expect::Guest(&[E::Wire, E::Ancestry, E::DiffShape, E::Ssz])));
    v.push(("seg_branch_tamper (S4)", with_tr(&|t| t.branches[0][0][0] ^= 1), Expect::Guest(&[E::Ancestry])));
    v.push(("spine_branch_tamper (S4)", with_tr(&|t| { let k = t.branches.len() - 1; t.branches[k][1][0] ^= 1; }), Expect::Guest(&[E::Ancestry])));
    v.push(("transition_wrong_target_opening", with_tr(&|t| t.open.header.proposer_index += 1), Expect::Guest(&[E::Opening])));
    v.push(("transition_state_tamper", with_tr(&|t| t.open.fields[11][0] ^= 1), Expect::Guest(&[E::Opening])));
    v.push(("diff_omit_change (漏报差分)", with_tr(&|t| { let k = t.ops.iter().position(|o| o.old.is_some()).unwrap(); t.ops.remove(k); }), Expect::Guest(&[E::RegistryRoot, E::Ssz, E::Wire])));
    v.push(("diff_open_unchanged (打开集含未变化索引)", with_tr(&|t| {
        let i = (1..).map(|k| t.ops[0].i + k).find(|i| !t.ops.iter().any(|o| o.i == *i)).unwrap();
        let k = t.ops.iter().position(|o| o.i > i).unwrap_or(t.ops.len());
        let o = t.ops[0].old.unwrap();
        t.ops.insert(k, OpM { i, old: Some(o), new: o, xy: None });
    }), Expect::Guest(&[E::DiffShape])));
    v.push(("diff_forge_new_exit (evict)", with_tr(&|t| { let k = t.ops.iter().position(|o| o.old.is_some()).unwrap(); t.ops[k].new[105..113].copy_from_slice(&1u64.to_le_bytes()); }), Expect::Guest(&[E::RegistryRoot, E::DiffMonotonic])));
    v.push(("diff_pubkey_change", with_tr(&|t| { let k = t.ops.iter().position(|o| o.old.is_some()).unwrap(); t.ops[k].new[5] ^= 1; }), Expect::Guest(&[E::DiffMonotonic, E::RegistryRoot])));
    v.push(("diff_bool_2 (P-17)", with_tr(&|t| { let k = t.ops.iter().position(|o| o.old.is_some()).unwrap(); t.ops[k].new[88] = 2; }), Expect::Guest(&[E::Ssz])));
    v.push(("diff_helper_tamper", with_tr(&|t| t.helpers[3][0] ^= 1), Expect::Guest(&[E::RegistryRoot])));
    v.push(("diff_extra_helper", with_tr(&|t| t.helpers.push([0; 32])), Expect::Guest(&[E::Wire])));
    {
        let mut w = base.clone();
        w.params.l_max = 1;
        v.push(("l_max_1 (hard bound t − V.epoch ≤ L_max)", w, Expect::Guest(&[E::Lookahead])));
    }
    {
        let mut w = base.clone();
        w.links.pop();
        v.push(("no_finalizing_link (S3)", w, Expect::Guest(&[E::Finality, E::Opening, E::Ancestry, E::Execution])));
    }
    {
        let mut w = base.clone();
        w.c1_branch[0][0] ^= 1;
        v.push(("spine_to_c1_tamper (S4)", w, Expect::Guest(&[E::Ancestry])));
    }
    {
        let mut w = base.clone();
        w.payload_fields[6][0] ^= 1;
        v.push(("exec_block_number_tamper (S6)", w, Expect::Guest(&[E::Execution])));
    }
    {
        let mut w = base.clone();
        w.payload_fields[6][9] = 1;
        v.push(("exec_block_number_noncanonical (P-17)", w, Expect::Guest(&[E::Execution])));
    }
    {
        let mut w = base.clone();
        w.body_branch[2][0] ^= 1;
        v.push(("exec_body_branch_tamper", w, Expect::Guest(&[E::Execution])));
    }
    {
        let mut w = base.clone();
        w.c0.1[0] ^= 1;
        v.push(("c0_root_tamper", w, Expect::Guest(&[E::AttData, E::Ancestry, E::Opening])));
    }
    v
}

/// Base job for the matrix (V1.2): table mode V_init = c0 − 7, C1 = c0 + 2, production parameters ⇒ the first
/// link has view age 8 > A_VIEW ⇒ one mandatory transition V_init → C0 before link 1.
pub fn run(a: &[String]) {
    let c0: u64 = a[2].parse().unwrap();
    let job = Job {
        aux: PathBuf::from(&a[0]),
        raw: PathBuf::from(&a[1]),
        params: builder::mainnet_params(),
        mode: Mode::Table(c0 - 7),
        c0,
        c1: c0 + 2,
    };
    let b = builder::build(&job);
    let honest = eth_fin_sp1_core::verify(&b.wit.encode(), &crate::VOLUNTEER).expect("honest witness must be accepted");
    assert_eq!(honest[239..271], b.a_init, "honest prev_acc == A(V_init)");
    assert_eq!(honest[271..303], b.a_last, "honest A1 == rebuild A(last view)");
    println!(
        "honest: ACCEPT (prev_acc == A(V_init), A1 == rebuild A(last view {}), transitions {:?})",
        b.last_view, b.transitions
    );
    #[cfg(feature = "sp1")]
    let exec_ctx = a.get(3).map(|elf| {
        use sp1_sdk::blocking::prelude::*;
        (sp1_sdk::blocking::ProverClient::builder().cpu().build(), Elf::from(std::fs::read(elf).unwrap()))
    });
    let (mut pass, mut fail) = (0, 0);
    for (name, w, exp) in cases(&b.wit) {
        let enc = w.encode();
        let r = eth_fin_sp1_core::verify(&enc, &crate::VOLUNTEER);
        let ok = match (&exp, &r) {
            (Expect::Guest(errs), Err(e)) => errs.contains(e),
            (Expect::L3AccMismatch, Ok(pv)) => pv[239..271] != b.a_init,
            _ => false,
        };
        let got = match &r {
            Ok(pv) => format!("ACCEPT prev_acc={}", &hex::encode(&pv[239..271])[..12]),
            Err(e) => format!("{e:?}"),
        };
        #[allow(unused_mut)]
        let mut zk = String::new();
        #[cfg(feature = "sp1")]
        {
            let zk_sel =
                std::env::var("MUTATE_ZK").map(|f| f.split(',').any(|x| name.starts_with(x))).unwrap_or(true);
            if let (Some((client, elf)), true) = (&exec_ctx, zk_sel) {
                zk = match crate::exec_one(client, elf, enc, &crate::VOLUNTEER) {
                    Ok((pv, _)) => format!(
                        " | zkvm ACCEPT (pv == native: {})",
                        r.as_ref().map(|n| n.to_vec() == pv).unwrap_or(false)
                    ),
                    Err(_) => format!(" | zkvm REJECT (native rejects: {})", r.is_err()),
                };
            }
        }
        #[cfg(not(feature = "sp1"))]
        let _ = enc;
        println!("{} {:52} -> {}{}", if ok { "PASS" } else { "FAIL" }, name, got, zk);
        if ok {
            pass += 1
        } else {
            fail += 1
        }
    }
    println!("negative matrix: {pass} pass, {fail} fail");
}
