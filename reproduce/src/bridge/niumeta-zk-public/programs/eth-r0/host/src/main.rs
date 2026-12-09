//! niumeta-eth-r0-host
//!   exec <batch|keepalive> <witness.bin>...   run the RISC Zero executor (no proving)
//!   diff <wit_dir>                            D-26 differential check against the SP1 outcomes
//!   image-id                                  print both image ids (bytes32 for IRiscZeroVerifier)
//!   prove-groth16 <batch|keepalive> <witness.bin> <out_dir>
//!                                             local prover (CPU unless built with cuda): succinct →
//!                                             Groth16 (shrink-wrap via docker), verifies the receipt
//!                                             and writes `seal.hex` (selector ‖ 256 B, the
//!                                             `encode_seal` layout of risc0-ethereum), `journal.hex`,
//!                                             `image_id.txt` for the forge verifier test (P3-C)
//!
//! `diff` reads every `<case>.wit` (§10.11 canonical byte stream) with its `<case>.kind`
//! (`batch` / `keepalive`) and `<case>.expect` (`pv <hex>` = SP1 accepted with these public
//! values, `reject` = SP1 rejected) written by `niumeta-eth-batch-host {matrix,negative,mutate}`,
//! runs the RISC Zero executor and requires the same outcome: identical journal bytes on accept,
//! no receipt on reject. Prints one CSV row per case and exits 1 on any disagreement.
//! Worker threads: `R0_JOBS` (default min(available_parallelism / 2, 16)).
use niumeta_eth_r0_methods::{KEEPALIVE_ELF, KEEPALIVE_ID, WITHDRAWAL_BATCH_ELF, WITHDRAWAL_BATCH_ID};
use risc0_zkvm::{get_prover_server, sha::Digest, ExecutorEnv, ExecutorImpl, ExitCode, NullSegmentRef, ProverOpts};
use std::sync::atomic::{AtomicUsize, Ordering};
use std::sync::Mutex;

fn hex(b: &[u8]) -> String {
    b.iter().map(|x| format!("{x:02x}")).collect()
}

struct Run {
    pv: Vec<u8>,
    total_cycles: u64,
    user_cycles: u64,
    paging_cycles: u64,
    reserved_cycles: u64,
    segments: usize,
}

fn exec_bytes(elf: &[u8], input: &[u8]) -> Result<Run, String> {
    let env = ExecutorEnv::builder().write_slice(input).build().map_err(|e| format!("env: {e}"))?;
    let mut ex = ExecutorImpl::from_elf(env, elf).map_err(|e| format!("elf: {e}"))?;
    let s = ex.run_with_callback(|_| Ok(Box::new(NullSegmentRef))).map_err(|e| format!("{e:#}"))?;
    if s.exit_code != ExitCode::Halted(0) {
        return Err(format!("exit_code {:?}", s.exit_code));
    }
    let st = s.stats();
    Ok(Run {
        pv: s.journal.as_ref().map(|j| j.bytes.clone()).unwrap_or_default(),
        total_cycles: st.total_cycles,
        user_cycles: st.user_cycles,
        paging_cycles: st.paging_cycles,
        reserved_cycles: st.reserved_cycles,
        segments: st.segments,
    })
}

fn elf_for(kind: &str) -> Option<&'static [u8]> {
    match kind {
        "batch" => Some(WITHDRAWAL_BATCH_ELF),
        "keepalive" => Some(KEEPALIVE_ELF),
        _ => None,
    }
}

fn first_line(e: &str) -> String {
    e.lines().next().unwrap_or("").trim().chars().take(160).collect()
}

fn diff(dir: &str) -> bool {
    let mut cases: Vec<String> = std::fs::read_dir(dir)
        .expect("read wit dir")
        .filter_map(|e| {
            let n = e.ok()?.file_name().into_string().ok()?;
            n.strip_suffix(".wit").map(str::to_string)
        })
        .collect();
    cases.sort();
    let jobs = std::env::var("R0_JOBS").ok().and_then(|v| v.parse().ok()).unwrap_or_else(|| {
        (std::thread::available_parallelism().map(|n| n.get()).unwrap_or(2) / 2).clamp(1, 16)
    });
    let next = AtomicUsize::new(0);
    let rows: Mutex<Vec<(String, bool, String)>> = Mutex::new(vec![]);
    std::thread::scope(|sc| {
        for _ in 0..jobs {
            sc.spawn(|| loop {
                let i = next.fetch_add(1, Ordering::SeqCst);
                let Some(name) = cases.get(i) else { break };
                let rd = |ext: &str| std::fs::read_to_string(format!("{dir}/{name}.{ext}")).unwrap().trim().to_string();
                let kind = rd("kind");
                let expect = rd("expect");
                let wit = std::fs::read(format!("{dir}/{name}.wit")).unwrap();
                let elf = elf_for(&kind).unwrap_or_else(|| panic!("{name}: unknown kind {kind}"));
                let (ok, row) = match (exec_bytes(elf, &wit), expect.strip_prefix("pv ")) {
                    (Ok(r), Some(want)) => {
                        let same = hex(&r.pv) == want;
                        (
                            same,
                            format!(
                                "{name},{kind},{},sp1_accept,r0_accept,{},{},{},{},{},{}",
                                if same { "AGREE" } else { "DIFF_PV" },
                                r.pv.len(),
                                r.total_cycles,
                                r.user_cycles,
                                r.paging_cycles,
                                r.reserved_cycles,
                                r.segments
                            ),
                        )
                    }
                    (Ok(r), None) => (
                        false,
                        format!("{name},{kind},DIFF_R0_ACCEPTS,sp1_reject,r0_accept,{},{},,,,", r.pv.len(), r.total_cycles),
                    ),
                    (Err(e), Some(_)) => {
                        (false, format!("{name},{kind},DIFF_R0_REJECTS,sp1_accept,r0_reject,,,,,,,\"{}\"", first_line(&e)))
                    }
                    (Err(e), None) => {
                        (true, format!("{name},{kind},AGREE,sp1_reject,r0_reject,,,,,,,\"{}\"", first_line(&e)))
                    }
                };
                rows.lock().unwrap().push((name.clone(), ok, row));
            });
        }
    });
    let mut rows = rows.into_inner().unwrap();
    rows.sort_by(|a, b| a.0.cmp(&b.0));
    println!("case,kind,verdict,sp1,r0,pv_len,total_cycles,user_cycles,paging_cycles,reserved_cycles,segments,r0_reason");
    let mut bad = 0usize;
    let (mut acc, mut rej) = (0usize, 0usize);
    for (_, ok, row) in &rows {
        println!("{row}");
        if !ok {
            bad += 1;
        } else if row.contains(",sp1_accept,") {
            acc += 1;
        } else {
            rej += 1;
        }
    }
    eprintln!("cases={} agree_accept={acc} agree_reject={rej} disagree={bad}", rows.len());
    bad == 0
}

fn prove_groth16(kind: &str, wit: &str, out: &str) -> Result<(), String> {
    let (elf, id) = match kind {
        "batch" => (WITHDRAWAL_BATCH_ELF, Digest::from(WITHDRAWAL_BATCH_ID)),
        "keepalive" => (KEEPALIVE_ELF, Digest::from(KEEPALIVE_ID)),
        _ => return Err(format!("unknown circuit {kind}")),
    };
    let input = std::fs::read(wit).map_err(|e| format!("read witness: {e}"))?;
    let env = ExecutorEnv::builder().write_slice(&input).build().map_err(|e| format!("env: {e}"))?;
    let opts = ProverOpts::groth16();
    let prover = get_prover_server(&opts).map_err(|e| format!("prover: {e:#}"))?;
    let t = std::time::Instant::now();
    let info = prover.prove(env, elf).map_err(|e| format!("prove: {e:#}"))?;
    eprintln!("proved in {:?}; total_cycles={} segments={}", t.elapsed(), info.stats.total_cycles, info.stats.segments);
    let r = info.receipt;
    r.verify(id).map_err(|e| format!("verify: {e:#}"))?;
    let g = r.inner.groth16().map_err(|e| format!("not groth16: {e:#}"))?;
    let mut seal = g.verifier_parameters.as_bytes()[..4].to_vec();
    seal.extend_from_slice(&g.seal);
    std::fs::create_dir_all(out).map_err(|e| e.to_string())?;
    std::fs::write(format!("{out}/seal.hex"), hex(&seal)).map_err(|e| e.to_string())?;
    std::fs::write(format!("{out}/journal.hex"), hex(&r.journal.bytes)).map_err(|e| e.to_string())?;
    std::fs::write(format!("{out}/image_id.txt"), format!("0x{}\n", hex(id.as_bytes()))).map_err(|e| e.to_string())?;
    println!("ok seal={}B selector=0x{} journal={}B", seal.len(), hex(&seal[..4]), r.journal.bytes.len());
    Ok(())
}

fn main() {
    let a: Vec<String> = std::env::args().collect();
    match a.get(1).map(String::as_str) {
        Some("prove-groth16") if a.len() == 5 => {
            if let Err(e) = prove_groth16(&a[2], &a[3], &a[4]) {
                eprintln!("{e}");
                std::process::exit(1);
            }
        }
        Some("image-id") => {
            println!("withdrawal-batch 0x{}", hex(Digest::from(WITHDRAWAL_BATCH_ID).as_bytes()));
            println!("keepalive 0x{}", hex(Digest::from(KEEPALIVE_ID).as_bytes()));
        }
        Some("diff") if a.len() == 3 => {
            if !diff(&a[2]) {
                std::process::exit(1);
            }
        }
        Some("exec") if a.len() >= 4 => {
            let Some(elf) = elf_for(&a[2]) else {
                eprintln!("unknown circuit {}", a[2]);
                std::process::exit(2);
            };
            for f in &a[3..] {
                let input = std::fs::read(f).expect("read witness");
                match exec_bytes(elf, &input) {
                    Ok(r) => println!(
                        "ok {f} total_cycles={} user_cycles={} paging_cycles={} reserved_cycles={} segments={} pv={}",
                        r.total_cycles,
                        r.user_cycles,
                        r.paging_cycles,
                        r.reserved_cycles,
                        r.segments,
                        hex(&r.pv)
                    ),
                    Err(e) => println!("reject {f} {}", first_line(&e)),
                }
            }
        }
        _ => {
            eprintln!("usage: niumeta-eth-r0-host exec <batch|keepalive> <witness.bin>... | diff <wit_dir> | image-id | prove-groth16 <batch|keepalive> <witness.bin> <out_dir>");
            std::process::exit(2);
        }
    }
}
