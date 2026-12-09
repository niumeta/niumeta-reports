//! Host driver for the RISC Zero inbound finality guest (untrusted side).
//!
//! ```text
//! eth-fin-r0-host build <raw_dir> <out.wit> --c0 E --c1 E [--vinit E] [--select rule|full]
//!                       [--mut KIND] [--t-bps 8500] [--lmax 64]
//! eth-fin-r0-host native <wit>            run the rule set natively, print PV
//! eth-fin-r0-host exec <wit> [--reimb-recipient HEX32]   zkVM executor (no proof): cycles + journal vs native
//! eth-fin-r0-host acc <raw_dir> <epoch>   third-tool A v2 straight from the state file
//! eth-fin-r0-host mutsuite <raw_dir> <c0> <links> [--exec]   negative tests (native, optionally zkVM)
//! eth-fin-r0-host image-id                print the guest image id
//! eth-fin-r0-host version                 one line: image_id, zkvm version, ELF sha256
//! eth-fin-r0-host verify <proof.bin> <pv.hex>   succinct receipt vs the embedded image id (in-block context)
//! eth-fin-r0-host prove-raw --raw DIR --c0 E --c1 E [--vinit E] [--lmax N] [--t-bps N] [--reimb-recipient HEX32]
//!                           --out DIR [--gpu N] [--exec]
//! eth-fin-r0-host pv --raw DIR --c0 E --c1 E [--vinit E] [--lmax N] [--t-bps N] [--reimb-recipient HEX32] [--exec]
//! ```
//! `--reimb-recipient`: 64 hex chars (optional `0x`), the feature-201 reimbursement recipient (P3-B V1.2.2 §3.1);
//! default all-zero (volunteer). The guest input is `recipient[32] ‖ witness`; the guest echoes the recipient at PV
//! offsets 402..434 and the statement output (0..402) is independent of it. PV is 434 B (868 hex chars).

mod beacon;
mod cst;
mod prove;
mod state;
mod tree;
mod witness;

use niumeta_eth_fin_r0_core::input::SliceSource;
use niumeta_eth_fin_r0_core::pv::{PV_BASE_LEN, REIMB_RECIPIENT_LEN};
use niumeta_eth_fin_r0_core::run::{run_guest, NoMeter};
use niumeta_eth_fin_r0_core::ssz::Zh;
use niumeta_eth_fin_r0_methods::{ETH_FIN_R0_ELF, ETH_FIN_R0_ID};
use risc0_zkvm::{ExecutorEnv, ExecutorImpl, ExitCode, NullSegmentRef};
use std::path::PathBuf;
use std::time::Instant;
use witness::{build, mainnet_params, Build, Mut};

fn arg_val(args: &[String], k: &str) -> Option<String> {
    args.iter().position(|a| a == k).map(|i| args[i + 1].clone())
}

fn parse_mut(s: &str) -> Mut {
    match s {
        "none" => Mut::None,
        "sigflip" => Mut::SigFlip,
        "sigswap" => Mut::SigSwap,
        "dupatt" => Mut::DupAtt,
        "wrongsource" => Mut::WrongSource,
        "slotepoch" => Mut::SlotEpoch,
        "inactive" => Mut::InactiveSigner,
        "dropsigner" => Mut::DropSigner,
        "tabdrop" => Mut::TableDropMember,
        "tabdup" => Mut::TableDupRecord,
        "tabstale" => Mut::TableStale,
        "diffomit" => Mut::DiffOmit,
        "diffpk" => Mut::DiffPubkey,
        "diffrevive" => Mut::DiffRevive,
        "below" => Mut::BelowThreshold,
        "leaforder" => Mut::LeafOrder,
        "execnum" => Mut::ExecNumber,
        "profileg" => Mut::ProfileG,
        "cindex" => Mut::CommitteeIndex,
        "xunforced" => Mut::TransferUnforced,
        "xskipped" => Mut::TransferSkipped,
        "diffunchanged" => Mut::DiffUnchanged,
        "badblockroot" => Mut::BadBlockRoot,
        "vinitnotolder" => Mut::VinitNotOlder,
        "skipepoch" => Mut::SkipEpoch,
        "stateslot" => Mut::StateSlotMismatch,
        "sszbool2" => Mut::SszBool2,
        "agginf" => Mut::AggInfinity,
        "tabempty" => Mut::TableEmpty,
        "epochhuge" => Mut::EpochHuge,
        "driftpass" => Mut::DriftEdgePass,
        "driftfail" => Mut::DriftEdgeFail,
        "offcurvesilent" => Mut::OffCurveSilent,
        "offcurvesigner" => Mut::OffCurveSigner,
        _ => panic!("unknown mutation {s}"),
    }
}

/// `build` flags: `--c0 E --c1 E [--vinit E] [--select rule|full] [--mut KIND] [--t-bps 8500] [--lmax 64]`
fn build_from_args(args: &[String]) -> (Vec<u8>, String) {
    let raw = PathBuf::from(&args[0]);
    let c0: u64 = arg_val(args, "--c0").expect("--c0").parse().unwrap();
    let c1: u64 = arg_val(args, "--c1").expect("--c1").parse().unwrap();
    let v_init = arg_val(args, "--vinit").map(|x| x.parse().unwrap());
    let select = arg_val(args, "--select").unwrap_or_else(|| "rule".into());
    let t_bps = arg_val(args, "--t-bps").map(|x| x.parse().unwrap()).unwrap_or(8500);
    let l_max = arg_val(args, "--lmax").map(|x| x.parse().unwrap()).unwrap_or(64);
    let mutation = parse_mut(&arg_val(args, "--mut").unwrap_or_else(|| "none".into()));
    let b = Build { raw, c0, c1, v_init, select, params: mainnet_params(t_bps, l_max), mutation };
    let (w, d) = build(&b);
    (w, format!("c0={c0} c1={c1} vinit={v_init:?} L_max={l_max} mut={mutation:?}\n{d}"))
}

/// `--reimb-recipient`: absent ⇒ all-zero (volunteer); present ⇒ exactly 32 bytes of hex (optional `0x`), else
/// usage error (exit 1, nothing on stdout).
fn recipient_arg(args: &[String]) -> [u8; REIMB_RECIPIENT_LEN] {
    let Some(v) = arg_val(args, "--reimb-recipient") else { return [0u8; REIMB_RECIPIENT_LEN] };
    let h = v.strip_prefix("0x").unwrap_or(&v);
    match hex::decode(h) {
        Ok(b) if b.len() == REIMB_RECIPIENT_LEN => b.try_into().unwrap(),
        _ => {
            eprintln!("usage: --reimb-recipient takes exactly 64 hex chars (32 bytes)");
            std::process::exit(1)
        }
    }
}

/// Guest input (stdin of the zkVM): `reimb_recipient[32] ‖ witness`.
fn guest_input(recipient: &[u8; REIMB_RECIPIENT_LEN], w: &[u8]) -> Vec<u8> {
    let mut v = Vec::with_capacity(REIMB_RECIPIENT_LEN + w.len());
    v.extend_from_slice(recipient);
    v.extend_from_slice(w);
    v
}

/// Native run of the whole guest statement over `recipient ‖ witness` (434 B PV).
fn native_pv(recipient: &[u8; REIMB_RECIPIENT_LEN], w: &[u8]) -> Result<Vec<u8>, niumeta_eth_fin_r0_core::Reject> {
    run_guest(SliceSource::new(&guest_input(recipient, w)), &mut NoMeter).map(|p| p.to_vec())
}

struct Run {
    pv: Vec<u8>,
    total: u64,
    user: u64,
    paging: u64,
    reserved: u64,
    segments: usize,
}

fn exec_bytes(input: &[u8]) -> Result<Run, String> {
    let env = ExecutorEnv::builder().write_slice(input).stdout(std::io::stderr()).build().map_err(|e| format!("env: {e}"))?;
    let mut ex = ExecutorImpl::from_elf(env, ETH_FIN_R0_ELF).map_err(|e| format!("elf: {e}"))?;
    let s = ex.run_with_callback(|_| Ok(Box::new(NullSegmentRef))).map_err(|e| format!("{e:#}"))?;
    if s.exit_code != ExitCode::Halted(0) {
        return Err(format!("exit_code {:?}", s.exit_code));
    }
    let st = s.stats();
    Ok(Run {
        pv: s.journal.as_ref().map(|j| j.bytes.clone()).unwrap_or_default(),
        total: st.total_cycles,
        user: st.user_cycles,
        paging: st.paging_cycles,
        reserved: st.reserved_cycles,
        segments: st.segments,
    })
}

fn print_pv(pv: &[u8]) {
    let be = |a: usize, n: usize| -> u64 {
        let mut x = 0u64;
        for b in &pv[a..a + n] {
            x = (x << 8) | *b as u64;
        }
        x
    };
    println!("pv_hex={}", hex::encode(pv));
    println!(
        "  prev=({}, {}) new=({}, {}) exec=#{} {} asc={} fork={} T={} S={} W={}",
        be(33, 8),
        hex::encode(&pv[41..45]),
        be(73, 8),
        hex::encode(&pv[81..85]),
        be(113, 8),
        hex::encode(&pv[121..125]),
        hex::encode(&pv[185..189]),
        hex::encode(&pv[217..221]),
        be(221, 2),
        be(223, 8),
        be(231, 8)
    );
    println!(
        "  A0={} A1={} slot={} digest={} links={} maxΔ={} rule={} inflow={} outflow={}",
        hex::encode(&pv[239..271]),
        hex::encode(&pv[271..303]),
        be(335, 8),
        hex::encode(&pv[343..347]),
        be(379, 4),
        be(383, 2),
        pv[385],
        be(386, 8),
        be(394, 8)
    );
    println!("  reimb_recipient={}", hex::encode(&pv[PV_BASE_LEN..]));
}

fn native(recipient: &[u8; REIMB_RECIPIENT_LEN], w: &[u8]) -> Result<Vec<u8>, String> {
    let t = Instant::now();
    let r = native_pv(recipient, w).map_err(|e| format!("{e:?}"));
    eprintln!("native: {:?} in {:.1}s", r.as_ref().map(|_| "ok"), t.elapsed().as_secs_f64());
    r
}

/// M2 §5 item 4: 1.2 × M0d per-link paging (≈ 0.12 G).
const PAGING_PER_LINK_M0D_X12: i64 = 144_000_000;
/// This implementation's per-link paging baseline (batch 2, V1.1 rules, blst: mainnet snapshot 2, V_init 488045, C0 488046, C1 488047 → 488048, marginal link).
const PAGING_PER_LINK_BASELINE: i64 = 101_013_875;

/// (mutation, c0, c1, v_init, L_max): every case is one real-data witness (raw snapshot 488015..488019).
/// (mutation, c0, c1, v_init, L_max, snapshot): snapshot 1 = raw (488015..488019), 3 = raw3 (488061..488084).
/// Transfer-based cases use raw3 with production L_max: V_init 488061, C0 488068 ⇒ the first link (age 8 > A_VIEW)
/// forces a transfer 488061 → 488068.
const MUTS: &[(&str, u64, u64, Option<u64>, u16, u8)] = &[
    ("sigflip", 488016, 488017, Some(488015), 64, 1),
    ("sigswap", 488016, 488017, Some(488015), 64, 1),
    ("dupatt", 488016, 488017, Some(488015), 64, 1),
    ("wrongsource", 488016, 488017, Some(488015), 64, 1),
    ("slotepoch", 488016, 488017, Some(488015), 64, 1),
    ("inactive", 488016, 488017, Some(488015), 64, 1),
    ("dropsigner", 488016, 488017, Some(488015), 64, 1),
    ("leaforder", 488016, 488017, Some(488015), 64, 1),
    ("below", 488016, 488017, Some(488015), 64, 1),
    ("execnum", 488016, 488017, Some(488015), 64, 1),
    ("profileg", 488016, 488017, Some(488015), 64, 1),
    ("cindex", 488016, 488017, Some(488015), 64, 1),
    ("tabdrop", 488016, 488017, Some(488015), 64, 1),
    ("tabdup", 488016, 488017, Some(488015), 64, 1),
    ("tabstale", 488016, 488017, Some(488015), 64, 1),
    ("vinitnotolder", 488016, 488017, Some(488015), 64, 1),
    ("xunforced", 488016, 488017, Some(488015), 64, 1),
    ("xskipped", 488068, 488069, Some(488061), 64, 3),
    ("diffomit", 488068, 488069, Some(488061), 64, 3),
    ("diffpk", 488068, 488069, Some(488061), 64, 3),
    ("diffrevive", 488068, 488069, Some(488061), 64, 3),
    ("diffunchanged", 488068, 488069, Some(488061), 64, 3),
    ("badblockroot", 488068, 488069, Some(488061), 64, 3),
    ("sszbool2", 488068, 488069, Some(488061), 64, 3),
    ("stateslot", 488016, 488017, Some(488015), 64, 1),
    ("agginf", 488016, 488017, Some(488015), 64, 1),
    ("tabempty", 488016, 488017, Some(488015), 64, 1),
    ("epochhuge", 488016, 488017, Some(488015), 64, 1),
    ("driftpass", 488016, 488017, Some(488015), 64, 1),
    ("driftfail", 488016, 488017, Some(488015), 64, 1),
    ("offcurvesilent", 488016, 488017, Some(488015), 64, 1),
    ("offcurvesigner", 488016, 488017, Some(488015), 64, 1),
    // V1.2: honest window where pending members sign (class-1 aggregates) — must be accepted
    ("none", 488072, 488073, Some(488068), 64, 3),
    // V1.2: hard bound — no newer Φ point (V_init far back, C0 = V_init + 1 … ) is exercised by unit tests
];

fn main() {
    let args: Vec<String> = std::env::args().skip(1).collect();
    match args.first().map(|s| s.as_str()) {
        Some("image-id") => {
            let id: Vec<u8> = ETH_FIN_R0_ID.iter().flat_map(|w| w.to_le_bytes()).collect();
            println!("image_id={}", hex::encode(id));
        }
        Some("build") => {
            let mut a = vec![args[1].clone()];
            a.extend_from_slice(&args[3..]);
            let (w, desc) = build_from_args(&a);
            std::fs::write(&args[2], &w).unwrap();
            println!("wrote {} ({} bytes) {desc}", args[2], w.len());
        }
        Some("pv") => {
            // Stable CLI for a third-party differential harness (see status doc “差分 CLI”).
            //   pv --raw DIR --c0 E --c1 E [--vinit E] [--lmax N] [--t-bps N] [--reimb-recipient HEX32] [--exec]
            // stdout, exactly one line:  PV <868 hex chars>  |  REJECT <code> <Name>  |  ASSEMBLY_FAIL <reason>
            // exit status:               0                   |  2                     |  3        (1 = usage error)
            let raw = arg_val(&args, "--raw").unwrap_or_else(|| {
                eprintln!("usage: pv --raw DIR --c0 E --c1 E [--vinit E] [--lmax N] [--t-bps N] [--reimb-recipient HEX32] [--exec]");
                std::process::exit(1)
            });
            let recipient = recipient_arg(&args);
            let mut a = vec![raw];
            for k in ["--c0", "--c1", "--vinit", "--lmax", "--t-bps"] {
                if let Some(v) = arg_val(&args, k) {
                    a.push(k.into());
                    a.push(v);
                }
            }
            let built = std::panic::catch_unwind(|| build_from_args(&a));
            let w = match built {
                Ok((w, _)) => w,
                Err(e) => {
                    let msg = e.downcast_ref::<String>().cloned().or_else(|| e.downcast_ref::<&str>().map(|s| s.to_string())).unwrap_or_default();
                    println!("ASSEMBLY_FAIL {}", msg.lines().next().unwrap_or("").replace(' ', "_"));
                    std::process::exit(3);
                }
            };
            let res: Result<Vec<u8>, (u16, String)> = if args.iter().any(|x| x == "--exec") {
                match exec_bytes(&guest_input(&recipient, &w)) {
                    Ok(r) => Ok(r.pv),
                    Err(e) => {
                        // guest panics with "rejected: <Name> (<code>)"
                        let name = e.split("rejected: ").nth(1).and_then(|r| r.split(' ').next()).unwrap_or("Unknown").to_string();
                        let code = e.split('(').nth(1).and_then(|r| r.split(')').next()).and_then(|c| c.parse().ok()).unwrap_or(0);
                        Err((code, name))
                    }
                }
            } else {
                native_pv(&recipient, &w).map_err(|e| (e as u16, format!("{e:?}")))
            };
            match res {
                Ok(pv) => {
                    println!("PV {}", hex::encode(pv));
                    std::process::exit(0);
                }
                Err((c, n)) => {
                    println!("REJECT {c} {n}");
                    std::process::exit(2);
                }
            }
        }
        Some("version") => {
            println!("{}", prove::version_line());
        }
        Some("verify") => {
            // verify <proof.bin> <pv.hex>: succinct receipt vs this host's embedded image id, with the in-block verifier
            // context (P3-M2 B6.1); prints `VERIFY_OK` (rc 0) or `VERIFY_FAIL <reason>` (rc 2)
            let (Some(p), Some(j)) = (args.get(1), args.get(2)) else {
                eprintln!("usage: verify <proof.bin> <pv.hex>");
                std::process::exit(1)
            };
            let proof = std::fs::read(p).unwrap_or_default();
            let pv = std::fs::read_to_string(j).ok().and_then(|h| hex::decode(h.trim()).ok()).unwrap_or_default();
            let t = Instant::now();
            match prove::verify_succinct(&proof, &pv) {
                Ok(()) => {
                    eprintln!("verify: {:.1} ms, pv {} B, proof {} B", t.elapsed().as_secs_f64() * 1e3, pv.len(), proof.len());
                    println!("VERIFY_OK");
                }
                Err(e) => {
                    println!("VERIFY_FAIL {}", e.lines().next().unwrap_or("").replace(' ', "_"));
                    std::process::exit(2);
                }
            }
        }
        Some("prove-raw") => {
            // prove-raw --raw DIR --c0 E --c1 E [--vinit E] [--lmax N] [--t-bps N] [--reimb-recipient HEX32] --out DIR [--gpu N] [--exec]
            // out DIR: pv.hex (434 B journal), reimb_recipient.hex (manifest: the recipient bound into PV 402..434),
            //          proof.bin (not with --exec)
            // stdout, exactly one line: PV <hex> | REJECT <code> <Name> | ASSEMBLY_FAIL <reason> | PROVE_FAIL <reason>
            // exit: 0 | 2 | 3 | 4 (PROVE_FAIL retryable: GPU / OOM / resource) | 5 (PROVE_FAIL permanent) ; 1 = usage
            let (Some(raw), Some(out)) = (arg_val(&args, "--raw"), arg_val(&args, "--out")) else {
                eprintln!("usage: prove-raw --raw DIR --c0 E --c1 E [--vinit E] [--lmax N] [--t-bps N] [--reimb-recipient HEX32] --out DIR [--gpu N] [--exec]");
                std::process::exit(1)
            };
            let recipient = recipient_arg(&args);
            if let Some(g) = arg_val(&args, "--gpu") {
                std::env::set_var("CUDA_VISIBLE_DEVICES", g);
            }
            let mut a = vec![raw];
            for k in ["--c0", "--c1", "--vinit", "--lmax", "--t-bps"] {
                if let Some(v) = arg_val(&args, k) {
                    a.push(k.into());
                    a.push(v);
                }
            }
            let fail = |msg: String, code: i32| -> ! {
                println!("PROVE_FAIL {}", msg.lines().next().unwrap_or("").replace(' ', "_"));
                std::process::exit(code)
            };
            let built = std::panic::catch_unwind(|| build_from_args(&a));
            let w = match built {
                Ok((w, _)) => w,
                Err(e) => {
                    let msg = e.downcast_ref::<String>().cloned().or_else(|| e.downcast_ref::<&str>().map(|s| s.to_string())).unwrap_or_default();
                    println!("ASSEMBLY_FAIL {}", msg.lines().next().unwrap_or("").replace(' ', "_"));
                    std::process::exit(3);
                }
            };
            let gi = guest_input(&recipient, &w);
            let pv = match native_pv(&recipient, &w) {
                Ok(p) => p,
                Err(e) => {
                    println!("REJECT {} {:?}", e as u16, e);
                    std::process::exit(2);
                }
            };
            if let Err(e) = std::fs::create_dir_all(&out) {
                fail(format!("out_dir: {e}"), prove::EXIT_PROVE_PERMANENT);
            }
            let out = PathBuf::from(out);
            let (proof, journal) = if args.iter().any(|x| x == "--exec") {
                // executor only (no proof.bin): journal must still equal the native PV
                match exec_bytes(&gi) {
                    Ok(r) if r.pv == pv => (None, r.pv),
                    Ok(_) => fail("journal_ne_native_pv".into(), prove::EXIT_PROVE_PERMANENT),
                    Err(e) => fail(format!("exec: {e}"), prove::EXIT_PROVE_PERMANENT),
                }
            } else {
                match prove::prove(&gi, &pv) {
                    Ok((p, j)) => (Some(p), j),
                    Err(prove::ProveErr::Retryable(m)) => fail(m, prove::EXIT_PROVE_RETRYABLE),
                    Err(prove::ProveErr::Permanent(m)) => fail(m, prove::EXIT_PROVE_PERMANENT),
                }
            };
            if let Some(p) = proof {
                if let Err(e) = std::fs::write(out.join("proof.bin"), p) {
                    fail(format!("write_proof: {e}"), prove::EXIT_PROVE_PERMANENT);
                }
            }
            if let Err(e) = std::fs::write(out.join("pv.hex"), hex::encode(&journal)) {
                fail(format!("write_pv: {e}"), prove::EXIT_PROVE_PERMANENT);
            }
            if let Err(e) = std::fs::write(out.join("reimb_recipient.hex"), hex::encode(recipient)) {
                fail(format!("write_recipient: {e}"), prove::EXIT_PROVE_PERMANENT);
            }
            println!("PV {}", hex::encode(journal));
        }
        Some("native") => {
            let w = std::fs::read(&args[1]).unwrap();
            match native(&recipient_arg(&args), &w) {
                Ok(pv) => print_pv(&pv),
                Err(e) => println!("REJECT {e}"),
            }
        }
        Some("exec") => {
            let w = std::fs::read(&args[1]).unwrap();
            let rcp = recipient_arg(&args);
            let nat = native(&rcp, &w);
            let t = Instant::now();
            match exec_bytes(&guest_input(&rcp, &w)) {
                Ok(r) => {
                    println!(
                        "exec ok total={} user={} paging={} reserved={} segments={} secs={:.1}",
                        r.total,
                        r.user,
                        r.paging,
                        r.reserved,
                        r.segments,
                        t.elapsed().as_secs_f64()
                    );
                    print_pv(&r.pv);
                    match nat {
                        Ok(p) if p == r.pv => println!("native == zkvm journal: YES"),
                        other => println!("native == zkvm journal: NO ({other:?})"),
                    }
                }
                Err(e) => println!("exec REJECT {e} (native {nat:?})"),
            }
        }
        Some("gate") => {
            // Per-link paging regression gate (P3-B §4.3 addition per M2 §5.4): marginal paging cycles of one extra
            // link (witness B = witness A + 1 link, same C0).
            let z = [0u8; REIMB_RECIPIENT_LEN];
            let a = exec_bytes(&guest_input(&z, &std::fs::read(&args[1]).unwrap())).expect("exec A");
            let b = exec_bytes(&guest_input(&z, &std::fs::read(&args[2]).unwrap())).expect("exec B");
            let dp = b.paging as i64 - a.paging as i64;
            let dt = b.total as i64 - a.total as i64;
            let du = b.user as i64 - a.user as i64;
            println!("gate: marginal link total={dt} user={du} paging={dp}");
            // (a) hard: ≤ 1.2 × this implementation's recorded baseline (catches access-order regressions such as
            //     the M0e window-bound defect, +0.22 G / link)
            let hard = PAGING_PER_LINK_BASELINE * 6 / 5;
            // (b) informative: M2 §5.4 absolute figure (1.2 × M0d ≈ 0.144 G), calibrated on a prototype with about
            //     half this implementation's user cycles per link (paging grows with segment count)
            if dp > PAGING_PER_LINK_M0D_X12 {
                println!("note: marginal paging {dp} > M0d-calibrated {PAGING_PER_LINK_M0D_X12} (informative)");
            }
            if dp > hard {
                println!("GATE FAIL: per-link paging {dp} > 1.2 × baseline {PAGING_PER_LINK_BASELINE}");
                std::process::exit(1);
            }
            println!("GATE PASS (≤ {hard})");
        }
        Some("classify") => {
            // classify <raw> <view epoch> <t_from> <t_to>
            let raw = PathBuf::from(&args[1]);
            let v: u64 = args[2].parse().unwrap();
            let (a, b): (u64, u64) = (args[3].parse().unwrap(), args[4].parse().unwrap());
            for t in a..=b {
                let (age, ok, c1, c2, s11, s12) = witness::classify(&raw, v, t);
                println!("view {v} t {t} age {age}: ok {ok} class1 {c1} class2 {c2}  S/W V1.1 {s11:.4} V1.2 {s12:.4}");
            }
        }
        Some("cst") => {
            let (_, bad) = cst::run(std::path::Path::new(&args[1]));
            std::process::exit(if bad == 0 { 0 } else { 1 });
        }
        Some("acc") => {
            let raw = PathBuf::from(&args[1]);
            let e: u64 = args[2].parse().unwrap();
            let zh = Zh::new();
            let st = state::State::load(std::fs::read(raw.join(format!("state_e{e}.ssz"))).unwrap(), &zh);
            let root = st.header().root(&zh);
            let (a, t) = witness::host_acc(&st, e, &root, &zh);
            println!("A_v2(third tool) e{e} root={} |T|={t} n={} A={}", hex::encode(root), st.n, hex::encode(a));
        }
        Some("mutsuite") => {
            let raw = args[1].clone();
            let do_exec = args.iter().any(|a| a == "--exec");
            let only = arg_val(&args, "--only");
            let raw3 = arg_val(&args, "--raw3").unwrap_or_else(|| "/data/niumeta-cargo/scratch/eth-fin-r0-data/raw3".into());
            for (mname, c0, c1, vi, lmax, snap) in MUTS {
                let raw = if *snap == 3 { raw3.clone() } else { raw.clone() };
                if only.as_deref().is_some_and(|o| !o.split(',').any(|x| x == *mname)) {
                    continue;
                }
                let mut a = vec![raw.clone(), "--c0".into(), c0.to_string(), "--c1".into(), c1.to_string(), "--lmax".into(), lmax.to_string(), "--mut".into(), mname.to_string()];
                if let Some(v) = vi {
                    a.push("--vinit".into());
                    a.push(v.to_string());
                }
                let (w, _) = build_from_args(&a);
                let z = [0u8; REIMB_RECIPIENT_LEN];
                let n = native(&z, &w);
                let verdict = match &n {
                    Ok(pv) => format!("ACCEPT (guest-level) prev_registry_accumulator={}", hex::encode(&pv[239..271])),
                    Err(e) => format!("reject {e}"),
                };
                let ex = if do_exec {
                    match exec_bytes(&guest_input(&z, &w)) {
                        Ok(r) => format!(
                            "zkvm ACCEPT total={} journal==native:{}",
                            r.total,
                            if n.as_ref().is_ok_and(|p| *p == r.pv) { "YES" } else { "NO" }
                        ),
                        Err(e) => format!("zkvm reject ({})", e.lines().next().unwrap_or("").chars().take(120).collect::<String>()),
                    }
                } else {
                    String::new()
                };
                println!("MUT {mname}: native {verdict} {ex}");
            }
        }
        _ => eprintln!("see module docs for usage"),
    }
}
