//! Continuous mainnet replay (batch 2 item 2): a chain of proofs over a data window at a fixed cadence.
//! Proof 1 is a rebind at C0 = `from`; every later proof is table mode with V_init = the previous proof's last view
//! and C0 = the previous C1 (cross-proof continuity is checked: prev_acc == previous A1). C1 = C0 + cadence, or the
//! next epoch whose finalized state is present in the snapshot (checkpoint-sync only serves the latest state, so a
//! few epochs are missing). Optional zkVM exec of table-mode proofs records gas and per-link cycles.

use crate::builder::{self, Job, Mode};
use std::io::Write;
use std::path::{Path, PathBuf};
use std::time::Instant;

fn have_state(raw: &Path, e: u64) -> bool {
    raw.join(format!("state_e{e}.ssz")).exists()
}
fn have_aux(aux: &Path, e: u64) -> bool {
    aux.join(format!("cp_{e}.json")).exists()
        && aux.join(format!("committees_{e}.json")).exists()
        && aux.join(format!("blocks/{}.json", e * 32 + 31)).exists()
}

pub fn run(a: &[String]) {
    let aux = PathBuf::from(&a[0]);
    let raw = PathBuf::from(&a[1]);
    let from: u64 = a[2].parse().unwrap();
    let to: u64 = a[3].parse().unwrap();
    let cadence: u64 = a[4].parse().unwrap();
    let out = PathBuf::from(&a[5]);
    let zk_every: u64 = a.get(7).map(|x| x.parse().unwrap()).unwrap_or(1);
    let wait_s: u64 = a.get(8).map(|x| x.parse().unwrap()).unwrap_or(0);
    std::fs::create_dir_all(&out).unwrap();
    let mut sum = std::fs::File::create(out.join("summary.tsv")).unwrap();
    writeln!(sum, "idx\tmode\tc0\tc1\tlinks\tatts\ttransitions\tnative_ms\tprev_ok\ta1_ok\tgas\tinstr\tlink_instr").unwrap();
    #[cfg(feature = "sp1")]
    let exec_ctx = a.get(6).filter(|s| *s != "-").map(|elf| {
        use sp1_sdk::blocking::prelude::*;
        (sp1_sdk::blocking::ProverClient::builder().cpu().build(), Elf::from(std::fs::read(elf).unwrap()))
    });
    let mut c0 = from;
    // REPLAY_START=table:E starts the chain in table mode with V_init = E (continuation of an earlier chain)
    let mut mode = match std::env::var("REPLAY_START").ok().and_then(|v| v.strip_prefix("table:").map(|e| e.parse().unwrap())) {
        Some(e) => Mode::Table(e),
        None => Mode::Rebind,
    };
    let mut prev_a1: Option<[u8; 32]> = None;
    let mut idx = 0u64;
    loop {
        // C1: first epoch ≥ c0 + cadence with a state; the snapshot must also cover blocks of C1+1 and C1+2
        // live mode: wait (up to `wait_s` seconds overall per proof) for the fetchers to bring the data
        let ready = |c0: u64| -> Option<u64> {
            let c1 = (c0 + cadence..=to).find(|&e| have_state(&raw, e))?;
            (have_aux(&aux, c1 + 2) && (c0 + 1..=c1 + 1).all(|e| have_aux(&aux, e))).then_some(c1)
        };
        let t0 = Instant::now();
        let c1 = loop {
            if let Some(c1) = ready(c0) {
                break Some(c1);
            }
            if c0 + cadence > to || t0.elapsed().as_secs() > wait_s {
                break None;
            }
            std::thread::sleep(std::time::Duration::from_secs(60));
        };
        let Some(c1) = c1 else { break };
        idx += 1;
        let params = match std::env::var("REPLAY_LMAX").ok().and_then(|v| v.parse().ok()) {
            Some(n) => builder::lmax_params(n),
            None => builder::mainnet_params(),
        };
        let job = Job { aux: aux.clone(), raw: raw.clone(), params, mode, c0, c1 };
        let b = match std::panic::catch_unwind(|| builder::build(&job)) {
            Ok(b) => b,
            Err(_) => {
                writeln!(sum, "{idx}\t{mode:?}\t{c0}\t{c1}\tASSEMBLY_FAIL").unwrap();
                break;
            }
        };
        let enc = b.wit.encode();
        let t = Instant::now();
        let r = eth_fin_sp1_core::verify(&enc, &crate::VOLUNTEER);
        let ms = t.elapsed().as_millis();
        let Ok(pv) = r else {
            writeln!(sum, "{idx}\t{mode:?}\t{c0}\t{c1}\tREJECT {:?}", r.err()).unwrap();
            break;
        };
        let prev_ok = match prev_a1 {
            None if matches!(mode, Mode::Table(_)) => pv[239..271] == b.a_init,
            None => pv[239..271] == [0u8; 32],
            Some(a1) => pv[239..271] == a1,
        };
        let a1_ok = pv[271..303] == b.a_last;
        let natts: Vec<usize> = b.wit.links.iter().map(|l| l.atts.len()).collect();
        #[allow(unused_mut)]
        let (mut gas, mut instr, mut per) = (String::from("-"), String::from("-"), String::from("-"));
        #[cfg(feature = "sp1")]
        if let Some((client, elf)) = &exec_ctx {
            if matches!(mode, Mode::Table(_)) && idx % zk_every == 0 {
                match crate::exec_one(client, elf, enc, &crate::VOLUNTEER) {
                    Ok((zpv, rep)) => {
                        assert_eq!(zpv, pv.to_vec(), "zkVM PV ≠ native PV");
                        std::fs::write(out.join(format!("exec_{idx}.txt")), &rep).unwrap();
                        let g = |k: &str| rep.lines().find_map(|l| l.strip_prefix(k)).unwrap_or("-").to_string();
                        gas = g("gas=Some(").trim_end_matches(')').to_string();
                        instr = g("total_instructions=");
                        per = rep
                            .lines()
                            .filter(|l| l.starts_with("tracker link_"))
                            .map(|l| l.split(" = ").nth(1).unwrap().split(' ').next().unwrap().to_string())
                            .collect::<Vec<_>>()
                            .join(",");
                    }
                    Err(e) => gas = format!("EXEC_ERR {e}"),
                }
            }
        }
        let _ = zk_every;
        writeln!(
            sum,
            "{idx}\t{}\t{c0}\t{c1}\t{}\t{:?}\t{:?}\t{ms}\t{prev_ok}\t{a1_ok}\t{gas}\t{instr}\t{per}",
            if matches!(mode, Mode::Rebind) { "rebind".to_string() } else { format!("table:{}", b.last_view) },
            b.wit.links.len(),
            natts,
            b.transitions
        )
        .unwrap();
        sum.flush().unwrap();
        eprintln!("[replay] proof {idx} {c0}->{c1} ok (prev {prev_ok}, a1 {a1_ok})");
        prev_a1 = Some(pv[271..303].try_into().unwrap());
        mode = Mode::Table(b.last_view);
        c0 = c1;
    }
}
