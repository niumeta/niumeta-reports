//! eth-fin-sp1-host — UNTRUSTED side of the P3-B SP1 guest (batch 1, E tier).
//!
//!   build    <aux> <raw> <out.wit> <mainnet|lmax:N> <rebind|table:V_INIT> <c0> <c1>   assembler (P3-B V1.1 §5.5)
//!   native   <wit> [<recipient>]         run the guest logic natively (prints PV)
//!   precheck <wit> <other_pv_hex_file> [<recipient>]   §5.6 native PV pre-check against the other implementation's PV
//!   exec     <elf> <wit> [<recipient>]   SP1 executor (feature `sp1`)
//!   version  [--elf PATH]               one line VERSION sp1=.. vkey=.. elf_sha256=.. (status doc §9.6)
//!   prove-raw <run-raw args> --out DIR  SP1 compressed proof → DIR/proof.bin + pv.hex (status doc §9.6)
//!   vkey     <elf>...                    SP1 vkey per ELF (feature `sp1`): `<elf> hash_bytes=<64 hex> bytes32=0x…`
//!                                        (`hash_bytes` = genesis pin `sp1_vkey_hash`, status doc §11)
//!   mutate   <aux> <raw> <c0> [<elf>]    real-data negative matrix
//!   replay   <aux> <raw> <from> <to> <cadence> <out_dir> [<elf>|- [<zk_every> [<wait_s>]]]   continuous replay
//!   synth-rebind <n> <m> <out.wit>       synthetic rebind witness (n validators, first m members)
//!   run-raw  --aux D --raw D --params mainnet|lmax:N --mode rebind|table:E --c0 E --c1 E
//!            STABLE third-party CLI (status doc §9): raw beacon data → assembler → native guest →
//!            [--exec [--elf PATH]] (status doc §9.5): additionally run the guest in the SP1 executor (needs feature `sp1`)
//!            one stdout line `PV <hex>` (exit 0) | `REJECT <code> <name>` (exit 1) | `ASSEMBLY_FAIL <msg>` (exit 2)
//!
//! REIMB-R2 (P3-B V1.2.2, feature 201; appended, backward compatible): every command that runs the guest takes the
//! reimbursement recipient — `run-raw` / `prove-raw` as `--reimb-recipient <64 hex>`, `native` / `exec` / `precheck`
//! as an optional trailing `<64 hex>` (an optional `0x` prefix is accepted). Absent ⇒ all-zero (volunteer). It is
//! passed to the guest as a second private input and echoed at PV 402..434; the PV is 434 B (`PV <868 hex>`).
mod builder;
mod model;
mod mutate;
mod reap;
mod state;
mod synth;
mod replay;
#[cfg(test)]
mod tests;

use builder::{Job, Mode};
use std::path::PathBuf;
use std::time::Instant;

/// Default `reimb_recipient`: all-zero = volunteer prover (P3-B V1.2.2 §3.1; design §4.2 item 1).
pub const VOLUNTEER: [u8; 32] = [0u8; 32];

/// Parse a recipient: exactly 32 bytes as 64 hex digits, optional `0x` prefix.
pub fn parse_recipient(s: &str) -> Result<[u8; 32], String> {
    let h = s.strip_prefix("0x").unwrap_or(s);
    if h.len() != 64 {
        return Err(format!("reimb recipient must be 64 hex digits (32 B), got {} chars", h.len()));
    }
    let v = hex::decode(h).map_err(|e| format!("reimb recipient: {e}"))?;
    Ok(v.try_into().unwrap())
}

/// Optional positional recipient at `a[i]` (absent ⇒ volunteer); a malformed value exits 64.
fn opt_recipient(a: &[String], i: usize) -> [u8; 32] {
    match a.get(i) {
        None => VOLUNTEER,
        Some(s) => parse_recipient(s).unwrap_or_else(|e| {
            eprintln!("{e}");
            std::process::exit(64)
        }),
    }
}

pub fn pv_show(pv: &[u8]) -> String {
    let be64 = |a: usize| u64::from_be_bytes(pv[a..a + 8].try_into().unwrap());
    let h = |a: usize| hex::encode(&pv[a..a + 32]);
    format!(
        "version {} gvr {}\n prev ({}, {})\n new  ({}, {}) slot {} state_root {}\n exec #{} hash {} state {}\n att_set {}\n fork {} prev_fork {} T {} S {} W {} (S/W {:.4})\n A0 {}\n A1 {}\n net {}\n links {} max_lookahead {} rule {} inflow {} outflow {}\n reimb_recipient {}",
        pv[0], h(1), be64(33), h(41), be64(73), h(81), be64(335), h(303), be64(113), h(121), h(153), h(185),
        hex::encode(&pv[217..221]), hex::encode(&pv[375..379]), u16::from_be_bytes([pv[221], pv[222]]), be64(223), be64(231),
        be64(223) as f64 / be64(231) as f64, h(239), h(271), h(343),
        u32::from_be_bytes(pv[379..383].try_into().unwrap()), u16::from_be_bytes([pv[383], pv[384]]), pv[385], be64(386), be64(394), h(402)
    )
}

fn main() {
    let a: Vec<String> = std::env::args().collect();
    match a.get(1).map(String::as_str) {
        Some("build") => {
            // N-3 (status doc §9.5): single-line panic report (location + full payload) so `run-raw` can carry the
            // complete reason in `ASSEMBLY_FAIL`.
            std::panic::set_hook(Box::new(|info| {
                let payload = if let Some(s) = info.payload().downcast_ref::<&str>() {
                    s.to_string()
                } else if let Some(s) = info.payload().downcast_ref::<String>() {
                    s.clone()
                } else {
                    "<non-string panic payload>".to_string()
                };
                let loc = info.location().map(|l| format!("{}:{}", l.file(), l.line())).unwrap_or_default();
                eprintln!("ASSEMBLY_PANIC {loc}: {}", payload.replace(['\n', '\r'], " "));
            }));
            let params = if a[5] == "mainnet" {
                builder::mainnet_params()
            } else {
                builder::lmax_params(a[5].strip_prefix("lmax:").unwrap().parse().unwrap())
            };
            let mode = match a[6].strip_prefix("table:") {
                Some(e) => Mode::Table(e.parse().unwrap()),
                None => Mode::Rebind,
            };
            let job = Job {
                aux: PathBuf::from(&a[2]),
                raw: PathBuf::from(&a[3]),
                params,
                mode,
                c0: a[7].parse().unwrap(),
                c1: a[8].parse().unwrap(),
            };
            let t = Instant::now();
            let b = builder::build(&job);
            let enc = b.wit.encode();
            std::fs::write(&a[4], &enc).unwrap();
            std::fs::write(
                format!("{}.meta", a[4]),
                format!(
                    "a_init {}\na_last {}\nlast_view {}\ntransitions {:?}\n",
                    hex::encode(b.a_init),
                    hex::encode(b.a_last),
                    b.last_view,
                    b.transitions
                ),
            )
            .unwrap();
            eprintln!("[build] {} bytes in {:?}", enc.len(), t.elapsed());
        }
        Some("precheck") => {
            let w = std::fs::read(&a[2]).unwrap();
            let other = hex::decode(std::fs::read_to_string(&a[3]).unwrap().trim()).unwrap();
            match eth_fin_sp1_core::verify(&w, &opt_recipient(&a, 4)) {
                Ok(pv) if pv.to_vec() == other => println!("PRECHECK OK: PVs byte-equal"),
                Ok(pv) => {
                    println!("PRECHECK MISMATCH — do not prove; keep snapshot + both witnesses\nsp1  {}\nother {}", hex::encode(pv), hex::encode(&other));
                    std::process::exit(2);
                }
                Err(e) => {
                    println!("PRECHECK: SP1 native rejects ({e:?}) — do not prove");
                    std::process::exit(3);
                }
            }
        }
        Some("synth-rebind") => {
            let w = synth::synth_rebind(a[2].parse().unwrap(), a[3].parse().unwrap());
            std::fs::write(&a[4], w.encode()).unwrap();
        }
        Some("run-raw") => std::process::exit(run_raw(&a[2..])),
        Some("replay") => replay::run(&a[2..]),
        Some("lagscan") => builder::lagscan(std::path::Path::new(&a[2]), std::path::Path::new(&a[3]), a[4].parse().unwrap(), a[5].parse().unwrap(), a[6].parse().unwrap()),
        Some("native") => {
            let w = std::fs::read(&a[2]).unwrap();
            let rr = opt_recipient(&a, 3);
            let t = Instant::now();
            match eth_fin_sp1_core::verify(&w, &rr) {
                Ok(pv) => {
                    println!("ACCEPT in {:?}\n{}\npv={}", t.elapsed(), pv_show(&pv), hex::encode(pv));
                    if let Ok(meta) = std::fs::read_to_string(format!("{}.meta", a[2])) {
                        for l in meta.lines() {
                            println!("meta {l}");
                        }
                        let get = |k: &str| meta.lines().find_map(|l| l.strip_prefix(k)).unwrap().to_string();
                        println!("A1 == host rebuild of last view: {}", hex::encode(&pv[271..303]) == get("a_last "));
                        println!("prev_acc: {}", if pv[239..271] == [0u8; 32] { "0 (rebind)".to_string() } else { format!("== A(V_init): {}", hex::encode(&pv[239..271]) == get("a_init ")) });
                    }
                }
                Err(e) => println!("REJECT {:?} ({}) in {:?}", e, e as u16, t.elapsed()),
            }
        }
        #[cfg(feature = "sp1")]
        Some("exec") => exec(&a[2], &a[3], &opt_recipient(&a, 4)),
        #[cfg(feature = "sp1")]
        Some("vkey") => vkey(&a[2..]),
        // status doc §9.6 (frozen CLI, appended): `version` and `prove-raw`.
        Some("version") => std::process::exit(version(&a[2..])),
        Some("prove-raw") => std::process::exit(prove_raw(&a[2..])),
        Some("mutate") => mutate::run(&a[2..]),
        _ => eprintln!("see module docs for usage"),
    }
}

#[cfg(feature = "sp1")]
pub fn exec_one(
    client: &sp1_sdk::blocking::CpuProver,
    elf: &sp1_sdk::blocking::prelude::Elf,
    w: Vec<u8>,
    recipient: &[u8],
) -> Result<(Vec<u8>, String), String> {
    use sp1_sdk::blocking::prelude::*;
    let stdin = guest_stdin(w, recipient);
    let t = Instant::now();
    match client.execute(elf.clone(), stdin).calculate_gas(true).run() {
        Ok((pv, report)) => {
            let mut s = format!(
                "exec_time={:?}\ntotal_instructions={}\ngas={:?}\ntouched_memory={}\n",
                t.elapsed(),
                report.total_instruction_count(),
                report.gas(),
                report.touched_memory_addresses
            );
            let mut ct: Vec<_> = report.cycle_tracker.iter().collect();
            ct.sort();
            for (k, v) in ct {
                s += &format!("tracker {k} = {v} (invocations {:?})\n", report.invocation_tracker.get(k));
            }
            for (k, v) in report.syscall_counts.iter() {
                if *v > 0 {
                    s += &format!("syscall {:?} = {}\n", k, v);
                }
            }
            Ok((pv.to_vec(), s))
        }
        Err(e) => Err(format!("{e}")),
    }
}

/// Guest stdin (program/src/main.rs): item 1 = witness, item 2 = 32 B `reimb_recipient`.
#[cfg(feature = "sp1")]
pub fn guest_stdin(w: Vec<u8>, recipient: &[u8]) -> sp1_sdk::blocking::prelude::SP1Stdin {
    let mut stdin = sp1_sdk::blocking::prelude::SP1Stdin::new();
    stdin.write_vec(w);
    stdin.write_vec(recipient.to_vec());
    stdin
}

#[cfg(feature = "sp1")]
fn vkey(elfs: &[String]) {
    use sp1_sdk::blocking::prelude::*;
    use sp1_sdk::blocking::ProverClient;
    let client = ProverClient::builder().cpu().build();
    for e in elfs {
        let pk = client.setup(Elf::from(std::fs::read(e).unwrap())).unwrap();
        let vk = pk.verifying_key();
        println!("{e} hash_bytes={} bytes32={}", hex::encode(vk.hash_bytes()), vk.bytes32());
    }
}

#[cfg(feature = "sp1")]
fn exec(elf: &str, wit: &str, rr: &[u8; 32]) {
    use sp1_sdk::blocking::prelude::*;
    use sp1_sdk::blocking::ProverClient;
    let client = ProverClient::builder().cpu().build();
    let elf = Elf::from(std::fs::read(elf).unwrap());
    let w = std::fs::read(wit).unwrap();
    let native = eth_fin_sp1_core::verify(&w, rr);
    match exec_one(&client, &elf, w, rr) {
        Ok((pv, rep)) => {
            print!("{rep}");
            println!("ACCEPT\n{}\npv={}", pv_show(&pv), hex::encode(&pv));
            println!("native == zkvm: {}", native.map(|n| n.to_vec() == pv).unwrap_or(false));
        }
        Err(e) => println!("REJECT (zkvm): {e}\nnative: {:?}", native.err()),
    }
}

/// Stable third-party CLI (status doc §9). Parses `--key value` pairs; no witness file is read or written.
type Kv = std::collections::HashMap<String, String>;

/// `--key value` parser shared by `run-raw` and `prove-raw`; `switches` are value-less.
fn parse_kv(args: &[String], usage: &str, switches: &[&str]) -> Result<Kv, i32> {
    let mut kv = Kv::new();
    let mut it = args.iter();
    while let Some(k) = it.next() {
        if switches.contains(&k.as_str()) {
            kv.insert(k.trim_start_matches("--").to_string(), String::new());
            continue;
        }
        let Some(v) = it.next() else {
            eprintln!("{usage}");
            return Err(64);
        };
        kv.insert(k.trim_start_matches("--").to_string(), v.clone());
    }
    Ok(kv)
}

/// `--reimb-recipient <64 hex>` (REIMB-R2; absent ⇒ all-zero = volunteer). `Err(64)` on a malformed value.
fn kv_recipient(kv: &Kv) -> Result<[u8; 32], i32> {
    match kv.get("reimb-recipient") {
        None => Ok(VOLUNTEER),
        Some(s) => parse_recipient(s).map_err(|e| {
            eprintln!("{e}");
            64
        }),
    }
}

/// Shared front half of `run-raw` / `prove-raw` (validation + assembler child process). `Err(code)` = already printed.
fn assemble(kv: &Kv, usage: &str) -> Result<Vec<u8>, i32> {
    let need = ["aux", "raw", "params", "mode", "c0", "c1"];
    if need.iter().any(|k| !kv.contains_key(*k)) {
        eprintln!("{usage}");
        return Err(64);
    }
    let params = match kv["params"].as_str() {
        "mainnet" => builder::mainnet_params(),
        x => match x.strip_prefix("lmax:").and_then(|n| n.parse().ok()) {
            Some(n) => builder::lmax_params(n),
            None => {
                eprintln!("bad --params");
                return Err(64);
            }
        },
    };
    let mode = match kv["mode"].strip_prefix("table:") {
        Some(e) => match e.parse() {
            Ok(e) => Mode::Table(e),
            Err(_) => return Err(64),
        },
        None if kv["mode"] == "rebind" => Mode::Rebind,
        None => return Err(64),
    };
    let (Ok(c0), Ok(c1)) = (kv["c0"].parse::<u64>(), kv["c1"].parse::<u64>()) else { return Err(64) };
    let _ = (params, mode, c0, c1);
    // The assembler runs in a child process (release profile is panic=abort, so a failed assembly cannot be caught
    // in-process); a non-zero child exit ⇒ ASSEMBLY_FAIL. The witness file is a private temporary.
    let tmp = std::env::temp_dir().join(format!("eth-fin-sp1-runraw-{}.wit", std::process::id()));
    let out = std::process::Command::new(std::env::current_exe().unwrap())
        .args(["build", &kv["aux"], &kv["raw"], tmp.to_str().unwrap(), &kv["params"], &kv["mode"], &kv["c0"], &kv["c1"]])
        .output();
    let ok = matches!(&out, Ok(o) if o.status.success());
    if !ok {
        let msg = out
            .map(|o| {
                let err = String::from_utf8_lossy(&o.stderr);
                let hook: Vec<&str> = err.lines().filter(|l| l.starts_with("ASSEMBLY_PANIC ")).collect();
                if !hook.is_empty() {
                    hook.join(" | ")
                } else {
                    // no hook line (e.g. killed by signal / OOM): keep the last non-empty stderr lines
                    let v: Vec<&str> = err.lines().filter(|l| !l.trim().is_empty()).collect();
                    v[v.len().saturating_sub(3)..].join(" | ")
                }
            })
            .unwrap_or_else(|e| e.to_string());
        let msg = msg.replace(['\n', '\r'], " ");
        println!("ASSEMBLY_FAIL {}", if msg.is_empty() { "assembler exited non-zero".into() } else { msg });
        let _ = std::fs::remove_file(&tmp);
        return Err(2);
    }
    let w = std::fs::read(&tmp).unwrap();
    let _ = std::fs::remove_file(&tmp);
    let _ = std::fs::remove_file(format!("{}.meta", tmp.display()));
    Ok(w)
}

fn run_raw(args: &[String]) -> i32 {
    const USAGE: &str = "usage: run-raw --aux D --raw D --params mainnet|lmax:N --mode rebind|table:E --c0 E --c1 E [--reimb-recipient HEX64] [--exec [--elf PATH]]";
    let kv = match parse_kv(args, USAGE, &["--exec"]) {
        Ok(kv) => kv,
        Err(c) => return c,
    };
    let rr = match kv_recipient(&kv) {
        Ok(r) => r,
        Err(c) => return c,
    };
    let w = match assemble(&kv, USAGE) {
        Ok(w) => w,
        Err(c) => return c,
    };
    let native = eth_fin_sp1_core::verify(&w, &rr);
    if kv.contains_key("exec") {
        if let Err(msg) = run_exec(&w, &rr, &native, kv.get("elf").map(String::as_str)) {
            println!("ASSEMBLY_FAIL {}", msg.replace(['\n', '\r'], " "));
            return 2;
        }
    }
    match native {
        Ok(pv) => {
            println!("PV {}", hex::encode(pv));
            0
        }
        Err(e) => {
            println!("REJECT {} {:?}", e as u16, e);
            1
        }
    }
}

type Pv = [u8; eth_fin_sp1_core::pv::PV_LEN];
type NativeR = Result<Pv, eth_fin_sp1_core::err::Error>;

/// `--exec` (status doc §9.5): run the guest ELF in the SP1 executor (no proof) on the same witness and require the
/// outcome to agree with the native run. `Err` ⇒ disagreement / executor failure (reported as `ASSEMBLY_FAIL EXEC_…`).
#[cfg(feature = "sp1")]
fn run_exec(w: &[u8], rr: &[u8; 32], native: &NativeR, elf: Option<&str>) -> Result<(), String> {
    use sp1_sdk::blocking::prelude::*;
    use sp1_sdk::blocking::ProverClient;
    let path = elf_path(elf);
    let bytes = std::fs::read(&path).map_err(|e| format!("EXEC_ERROR cannot read guest ELF {}: {e}", path.display()))?;
    let client = ProverClient::builder().cpu().build();
    let t = Instant::now();
    let r = exec_one(&client, &Elf::from(bytes), w.to_vec(), rr);
    eprintln!("[exec] {:?}", t.elapsed());
    match (r, native) {
        (Ok((pv, rep)), Ok(n)) => {
            for l in rep.lines().filter(|l| l.starts_with("gas=") || l.starts_with("total_instructions=")) {
                eprintln!("[exec] {l}");
            }
            if pv == n.to_vec() {
                Ok(())
            } else {
                Err(format!("EXEC_MISMATCH native PV {} != executor PV {}", hex::encode(n), hex::encode(&pv)))
            }
        }
        (Ok((pv, _)), Err(e)) => Err(format!("EXEC_MISMATCH native rejects ({e:?}) but executor accepts PV {}", hex::encode(&pv))),
        (Err(m), Ok(n)) => Err(format!("EXEC_MISMATCH native accepts PV {} but executor fails: {m}", hex::encode(n))),
        (Err(m), Err(_)) => {
            eprintln!("[exec] executor also fails (expected for a rejected witness): {m}");
            Ok(())
        }
    }
}

#[cfg(not(feature = "sp1"))]
fn run_exec(_: &[u8], _: &[u8; 32], _: &NativeR, _: Option<&str>) -> Result<(), String> {
    Err("EXEC_ERROR this binary was built without feature `sp1`".to_string())
}

/// Guest ELF lookup (status doc §9.5): `--elf PATH` > env `ETH_FIN_SP1_ELF` > `eth-fin-sp1-program` next to the executable.
fn elf_path(opt: Option<&str>) -> PathBuf {
    match opt {
        Some(p) => PathBuf::from(p),
        None => match std::env::var_os("ETH_FIN_SP1_ELF") {
            Some(p) => PathBuf::from(p),
            None => std::env::current_exe().unwrap().with_file_name("eth-fin-sp1-program"),
        },
    }
}

// ---- status doc §9.6: `version` / `prove-raw` -------------------------------------------------------------------------------

/// Exit codes of `prove-raw` (besides the `run-raw` ones 0 / 1 / 2 / 64).
const RC_PROVE_RETRYABLE: i32 = 3; // resource / environment (OOM-like, GPU, I/O): same input may succeed on retry
const RC_PROVE_PERMANENT: i32 = 4; // deterministic (ELF unreadable, PV mismatch, prover/executor rejects): do not retry
const RC_EXEC_ONLY: i32 = 5; // `--exec-only` flow test: executor ran, NO proof was produced

fn prove_fail(rc: i32, msg: impl std::fmt::Display) -> i32 {
    println!("PROVE_FAIL {}", msg.to_string().replace(['\n', '\r'], " "));
    rc
}

/// Heuristic split of SDK / OS error text into retryable (resource / environment) and permanent.
fn prove_err_is_retryable(m: &str) -> bool {
    let l = m.to_ascii_lowercase();
    ["out of memory", "oom", "cuda", "gpu", "no space", "timed out", "timeout", "connection", "resource temporarily", "cannot allocate", "broken pipe", "killed"]
        .iter()
        .any(|k| l.contains(k))
}

/// `version`: one stdout line `VERSION sp1=<ver> vkey=<hash_bytes hex> elf_sha256=<hex>` (ELF lookup order of §9.5; `--elf PATH` accepted).
fn version(args: &[String]) -> i32 {
    let kv = match parse_kv(args, "usage: version [--elf PATH]", &[]) {
        Ok(kv) => kv,
        Err(c) => return c,
    };
    version_impl(kv.get("elf").map(String::as_str))
}

#[cfg(feature = "sp1")]
fn version_impl(elf: Option<&str>) -> i32 {
    use sha2::{Digest, Sha256};
    use sp1_sdk::blocking::prelude::*;
    use sp1_sdk::blocking::ProverClient;
    let path = elf_path(elf);
    let bytes = match std::fs::read(&path) {
        Ok(b) => b,
        Err(e) => {
            eprintln!("cannot read guest ELF {}: {e}", path.display());
            return RC_PROVE_PERMANENT;
        }
    };
    let sha = hex::encode(Sha256::digest(&bytes));
    let client = ProverClient::builder().cpu().build();
    let pk = match client.setup(Elf::from(bytes)) {
        Ok(pk) => pk,
        Err(e) => {
            eprintln!("setup failed: {e}");
            return RC_PROVE_PERMANENT;
        }
    };
    println!("VERSION sp1={} vkey={} elf_sha256={}", SP1_SDK_VERSION, hex::encode(pk.verifying_key().hash_bytes()), sha);
    0
}

#[cfg(not(feature = "sp1"))]
fn version_impl(_: Option<&str>) -> i32 {
    eprintln!("this binary was built without feature `sp1`");
    RC_PROVE_PERMANENT
}

/// Pinned in the workspace `Cargo.toml` as `sp1-sdk = "=6.10.0"` (`SP1_CIRCUIT_VERSION` is the circuit version, 6.1.0, not this).
#[cfg(feature = "sp1")]
const SP1_SDK_VERSION: &str = "6.10.0";

const PROVE_USAGE: &str = "usage: prove-raw --aux D --raw D --params mainnet|lmax:N --mode rebind|table:E --c0 E --c1 E --out DIR [--reimb-recipient HEX64] [--elf PATH] [--gpu N] [--exec-only]";

/// `prove-raw` (status doc §9.6): assemble (as `run-raw`), native run, then SP1 compressed (STARK) proof of the guest ELF.
fn prove_raw(args: &[String]) -> i32 {
    let kv = match parse_kv(args, PROVE_USAGE, &["--exec-only"]) {
        Ok(kv) => kv,
        Err(c) => return c,
    };
    let Some(out) = kv.get("out").map(PathBuf::from) else {
        eprintln!("{PROVE_USAGE}");
        return 64;
    };
    let rr = match kv_recipient(&kv) {
        Ok(r) => r,
        Err(c) => return c,
    };
    let w = match assemble(&kv, PROVE_USAGE) {
        Ok(w) => w,
        Err(c) => return c,
    };
    let pv = match eth_fin_sp1_core::verify(&w, &rr) {
        Ok(pv) => pv,
        Err(e) => {
            // The guest rejects this witness: there is nothing to prove.
            println!("REJECT {} {:?}", e as u16, e);
            return 1;
        }
    };
    if let Err(e) = std::fs::create_dir_all(&out) {
        return prove_fail(RC_PROVE_RETRYABLE, format!("IO cannot create --out {}: {e}", out.display()));
    }
    prove_impl(&kv, &w, &rr, &pv, &out)
}

/// Reap leftover children now (idempotent; the guard repeats it on return).
#[cfg(feature = "sp1")]
fn _reap_now(_: &crate::reap::ReapGuard) {
    let n = crate::reap::reap_descendants(std::time::Duration::from_secs(10));
    if n > 0 {
        eprintln!("[reap] killed {n} leftover child process(es)");
    }
}

#[cfg(not(feature = "sp1"))]
fn prove_impl(_: &Kv, _: &[u8], _: &[u8; 32], _: &Pv, _: &std::path::Path) -> i32 {
    prove_fail(RC_PROVE_PERMANENT, "NO_SP1 this binary was built without feature `sp1`")
}

#[cfg(feature = "sp1")]
fn prove_impl(kv: &Kv, w: &[u8], rr: &[u8; 32], pv: &Pv, out: &std::path::Path) -> i32 {
    use sp1_sdk::blocking::prelude::*;
    use sp1_sdk::blocking::ProverClient;
    let path = elf_path(kv.get("elf").map(String::as_str));
    let bytes = match std::fs::read(&path) {
        Ok(b) => b,
        Err(e) => return prove_fail(RC_PROVE_PERMANENT, format!("ELF cannot read guest ELF {}: {e}", path.display())),
    };
    let elf = Elf::from(bytes);
    // Every return below (incl. unwind) reclaims the GPU server child; see reap.rs. Declared first ⇒ dropped last.
    let _reap = crate::reap::ReapGuard;
    let stdin = guest_stdin(w.to_vec(), rr);

    macro_rules! classify {
        ($what:expr, $e:expr) => {{
            let m = format!("{}: {}", $what, $e);
            return prove_fail(if prove_err_is_retryable(&m) { RC_PROVE_RETRYABLE } else { RC_PROVE_PERMANENT }, m);
        }};
    }
    macro_rules! run {
        ($client:expr) => {{
            // `ManuallyDrop`: sp1-cuda 6.10.0 `CudaClientInner::drop` / `SessionKey::drop` panic without a tokio reactor
            // (pk.rs:63, rc 134). Never dropped; the GPU server child is killed by `_reap` instead (process exits right after).
            let client = std::mem::ManuallyDrop::new($client);
            let pk = match client.setup(elf.clone()) {
                Ok(pk) => std::mem::ManuallyDrop::new(pk),
                Err(e) => classify!("SETUP", e),
            };
            let vk = pk.verifying_key().clone();
            if kv.contains_key("exec-only") {
                // flow test: run the ELF in the executor only; NO proof is produced.
                let r = client.execute(elf.clone(), stdin.clone()).run();
                return match r {
                    Ok((got, _)) if got.to_vec() == pv.to_vec() => {
                        let _ = std::fs::write(out.join("pv.hex"), hex::encode(pv));
                        let _ = std::fs::write(out.join("reimb_recipient.hex"), hex::encode(rr));
                        prove_fail(RC_EXEC_ONLY, format!("EXEC_ONLY no proof produced; executor PV == native PV {}", hex::encode(pv)))
                    }
                    Ok((got, _)) => prove_fail(RC_PROVE_PERMANENT, format!("PV_MISMATCH executor PV {} != native PV {}", hex::encode(got.to_vec()), hex::encode(pv))),
                    Err(e) => classify!("EXECUTE", e),
                };
            }
            let t = Instant::now();
            let proof = match client.prove(&*pk, stdin.clone()).compressed().run() {
                Ok(p) => p,
                Err(e) => classify!("PROVE", e),
            };
            eprintln!("[prove] {:?}", t.elapsed());
            if proof.public_values.to_vec() != pv.to_vec() {
                return prove_fail(RC_PROVE_PERMANENT, format!("PV_MISMATCH proof PV {} != native PV {}", hex::encode(proof.public_values.to_vec()), hex::encode(pv)));
            }
            if let Err(e) = client.verify(&proof, &vk, None) {
                return prove_fail(RC_PROVE_PERMANENT, format!("SELF_VERIFY {e}"));
            }
            // On-chain wire format (P2-C §8): bincode-1 `SP1Proof` (variant `Compressed`).
            let bin = match bincode::serialize(&proof.proof) {
                Ok(b) => b,
                Err(e) => return prove_fail(RC_PROVE_PERMANENT, format!("SERIALIZE {e}")),
            };
            // proof.bin last, via rename, so its presence means pv.hex / vkey.hex / reimb_recipient.hex are complete.
            // reimb_recipient.hex (REIMB-R2 manifest entry) == pv[402..434] by construction (the guest echoes it).
            let tmp = out.join("proof.bin.tmp");
            let res = std::fs::write(out.join("pv.hex"), hex::encode(pv))
                .and_then(|_| std::fs::write(out.join("vkey.hex"), hex::encode(vk.hash_bytes())))
                .and_then(|_| std::fs::write(out.join("reimb_recipient.hex"), hex::encode(rr)))
                .and_then(|_| std::fs::write(&tmp, &bin))
                .and_then(|_| std::fs::rename(&tmp, out.join("proof.bin")));
            if let Err(e) = res {
                return prove_fail(RC_PROVE_RETRYABLE, format!("IO cannot write --out {}: {e}", out.display()));
            }
            // All artifacts are on disk and self-verified: reclaim the GPU server BEFORE reporting success.
            _reap_now(&_reap);
            println!("PV {}", hex::encode(pv));
            0
        }};
    }

    if let Some(g) = kv.get("gpu") {
        #[cfg(feature = "cuda")]
        {
            if g.parse::<u32>().is_err() {
                return 64;
            }
            // SAFETY of ordering: set before any CUDA initialisation; single-threaded at this point.
            std::env::set_var("CUDA_VISIBLE_DEVICES", g);
            return run!(ProverClient::builder().cuda().build());
        }
        #[cfg(not(feature = "cuda"))]
        {
            let _ = g;
            return prove_fail(RC_PROVE_PERMANENT, "NO_CUDA --gpu needs a binary built with `--features cuda`");
        }
    }
    run!(ProverClient::builder().cpu().build())
}
