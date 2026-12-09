//! `prove-raw` / `version` (frozen CLI additions, P3-M2 B6). Host-side only; the guest and its image id are untouched.
//!
//! Receipt wire format (P2-C §8): bincode 1 (`bincode::serialize`, fixint little-endian) of
//! `SuccinctReceipt<ReceiptClaim>` (= `receipt.inner.succinct()`), exactly what the in-block verifier decodes.
//! The journal is NOT part of `proof.bin`; it goes to `pv.hex`.

use niumeta_eth_fin_r0_methods::{ETH_FIN_R0_ELF, ETH_FIN_R0_ID};
use risc0_zkvm::{
    default_prover, Digest, ExecutorEnv, InnerReceipt, Receipt, ReceiptClaim, ProverOpts, SuccinctReceipt,
    VerifierContext,
};
use sha2::{Digest as _, Sha256};

/// Exit statuses of `prove-raw` (stdout is always exactly one line).
pub const EXIT_PROVE_RETRYABLE: i32 = 4;
pub const EXIT_PROVE_PERMANENT: i32 = 5;

pub fn image_id_bytes() -> [u8; 32] {
    let mut o = [0u8; 32];
    for (i, w) in ETH_FIN_R0_ID.iter().enumerate() {
        o[i * 4..i * 4 + 4].copy_from_slice(&w.to_le_bytes());
    }
    o
}

pub fn version_line() -> String {
    let elf = hex::encode(Sha256::digest(ETH_FIN_R0_ELF));
    format!("image_id=0x{} zkvm=risc0-zkvm-3.1.0 elf_sha256={}", hex::encode(image_id_bytes()), elf)
}

/// Same context as the in-block verifier (`eth-zk-verify`): empty + default hash suites + default succinct params.
pub fn verify_succinct(bytes: &[u8], journal: &[u8]) -> Result<(), String> {
    use bincode::Options;
    let sr: SuccinctReceipt<ReceiptClaim> = bincode::options()
        .with_fixint_encoding()
        .allow_trailing_bytes()
        .with_limit(bytes.len() as u64 + 64)
        .deserialize(bytes)
        .map_err(|e| format!("decode: {e}"))?;
    let ctx = VerifierContext::empty()
        .with_suites(VerifierContext::default_hash_suites())
        .with_succinct_verifier_parameters(risc0_zkvm::SuccinctReceiptVerifierParameters::default());
    Receipt::new(InnerReceipt::Succinct(sr), journal.to_vec())
        .verify_with_context(&ctx, Digest::from_bytes(image_id_bytes()))
        .map_err(|e| format!("verify: {e}"))
}

/// Stage in which a failure happened; classification depends on it (P3-M2 B6.5).
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Stage {
    /// Building the executor env (deterministic).
    Env,
    /// `prove_with_opts`: executor + segment proving + lift/join/resolve. Failures here are resource/device
    /// problems or the proving system / GPU producing a segment proof that fails its own verification
    /// (non-deterministic: the same input succeeds on retry).
    Prove,
    /// Journal != native PV, non-succinct receipt, encode, final self-verify: deterministic.
    Deterministic,
}

const RESOURCE_KEYS: &[&str] =
    &["out of memory", "oom", "cuda", "gpu", "device", "no space", "alloc", "resource temporarily", "timed out"];
/// Proving-system / GPU self-verification failures (observed: `verify_segment: verification indicates proof is invalid`).
const PROOF_SYSTEM_KEYS: &[&str] = &["verify_segment", "proof is invalid", "verification indicates"];

/// Retryable (rc 4) vs permanent (rc 5). Only the `Prove` stage can be retryable.
pub fn classify(stage: Stage, msg: &str) -> bool {
    if stage != Stage::Prove {
        return false;
    }
    let m = msg.to_lowercase();
    RESOURCE_KEYS.iter().chain(PROOF_SYSTEM_KEYS).any(|k| m.contains(k))
}

pub enum ProveErr {
    Retryable(String),
    Permanent(String),
}

/// Measured GPU memory peak is 13.4 GB (P3-M2 B6.2); require 16 GiB free.
pub const MIN_FREE_VRAM_MIB: u64 = 16 * 1024;

/// Parse `nvidia-smi --query-gpu=memory.free --format=csv,noheader,nounits` output: min over listed GPUs.
pub fn parse_free_mib(out: &str) -> Option<u64> {
    let v: Vec<u64> = out.lines().filter(|l| !l.trim().is_empty()).map(|l| l.trim().parse().ok()).collect::<Option<_>>()?;
    v.into_iter().min()
}

pub fn vram_check(free_mib: u64) -> Result<(), String> {
    if free_mib < MIN_FREE_VRAM_MIB {
        Err(format!("gpu_free_vram_insufficient: {free_mib} MiB free < {MIN_FREE_VRAM_MIB} MiB required"))
    } else {
        Ok(())
    }
}

/// Ask nvidia-smi for the free memory of the visible device (`CUDA_VISIBLE_DEVICES`, set by `--gpu`).
/// Unavailable tool / unparsable output => `None` (check skipped, proving proceeds).
#[cfg(feature = "cuda")]
fn gpu_free_mib() -> Option<u64> {
    let mut cmd = std::process::Command::new("nvidia-smi");
    cmd.args(["--query-gpu=memory.free", "--format=csv,noheader,nounits"]);
    if let Ok(id) = std::env::var("CUDA_VISIBLE_DEVICES") {
        let id = id.split(',').next().unwrap_or("").trim().to_string();
        if id.chars().all(|c| c.is_ascii_digit()) && !id.is_empty() {
            cmd.args(["-i", &id]);
        }
    }
    let o = cmd.output().ok()?;
    if !o.status.success() {
        return None;
    }
    parse_free_mib(&String::from_utf8_lossy(&o.stdout))
}

/// Prove the guest input `reimb_recipient[32] ‖ witness`; journal (434 B) must equal `native_pv`.
/// Returns `(succinct receipt bytes, journal)`.
pub fn prove(guest_input: &[u8], native_pv: &[u8]) -> Result<(Vec<u8>, Vec<u8>), ProveErr> {
    let cls = |st: Stage, m: String| if classify(st, &m) { ProveErr::Retryable(m) } else { ProveErr::Permanent(m) };
    #[cfg(feature = "cuda")]
    if let Some(free) = gpu_free_mib() {
        // retryable by construction: a GPU squatter (leftover process) is a resource problem, not a proof problem
        vram_check(free).map_err(|m| ProveErr::Retryable(m))?;
    }
    let env = ExecutorEnv::builder()
        .write_slice(guest_input)
        .stdout(std::io::stderr())
        .build()
        .map_err(|e| cls(Stage::Env, format!("env: {e:#}")))?;
    let info = default_prover()
        .prove_with_opts(env, ETH_FIN_R0_ELF, &ProverOpts::succinct())
        .map_err(|e| cls(Stage::Prove, format!("prove: {e:#}")))?;
    let journal = info.receipt.journal.bytes.clone();
    if journal != native_pv {
        return Err(ProveErr::Permanent("journal_ne_native_pv".into()));
    }
    let sr = info.receipt.inner.succinct().map_err(|e| ProveErr::Permanent(format!("not_succinct: {e:#}")))?;
    let bytes = bincode::serialize(sr).map_err(|e| ProveErr::Permanent(format!("encode: {e}")))?;
    verify_succinct(&bytes, &journal).map_err(|e| ProveErr::Permanent(format!("self_verify: {e}")))?;
    Ok((bytes, journal))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn segment_self_verify_failure_is_retryable() {
        assert!(classify(Stage::Prove, "prove: verify_segment: verification indicates proof is invalid"));
        assert!(classify(Stage::Prove, "prove: CUDA error: out of memory"));
        assert!(classify(Stage::Prove, "prove: operation timed out"));
    }

    #[test]
    fn deterministic_failures_are_permanent() {
        assert!(!classify(Stage::Deterministic, "self_verify: verify: proof is invalid"));
        assert!(!classify(Stage::Deterministic, "journal_ne_native_pv"));
        assert!(!classify(Stage::Env, "env: bad gpu thing"));
        assert!(!classify(Stage::Prove, "prove: guest panicked: assertion failed"));
    }

    #[test]
    fn vram_parse_and_check() {
        assert_eq!(parse_free_mib("24000\n"), Some(24000));
        assert_eq!(parse_free_mib("4000\n24000\n"), Some(4000));
        assert_eq!(parse_free_mib("N/A\n"), None);
        assert_eq!(parse_free_mib(""), None);
        assert!(vram_check(MIN_FREE_VRAM_MIB).is_ok());
        assert!(vram_check(4000).unwrap_err().contains("insufficient"));
    }
}
