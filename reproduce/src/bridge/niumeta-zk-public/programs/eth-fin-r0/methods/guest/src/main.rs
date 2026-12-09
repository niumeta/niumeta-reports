//! RISC Zero guest: inbound Ethereum finality (P3-B E tier). Reads `reimb_recipient[32] ‖ witness` from stdin,
//! evaluates the statement in `niumeta-eth-fin-r0-core::run`, and commits exactly the 434-byte PV (P3-B V1.2.2: the
//! 402-byte statement output followed by the recipient echoed verbatim) with `commit_slice` (P-12).
//! Any rejection panics: no receipt can exist for a witness that fails a rule (P-5).
#![no_main]

use niumeta_eth_fin_r0_core::input::Source;
use niumeta_eth_fin_r0_core::{Reject, R};
use risc0_zkvm::guest::env;
use std::io::Read;

risc0_zkvm::guest::entry!(main);

struct Stdin(risc0_zkvm::guest::env::FdReader);

impl Source for Stdin {
    fn read_exact(&mut self, buf: &mut [u8]) -> R<()> {
        self.0.read_exact(buf).map_err(|_| Reject::Input)
    }
    fn at_end(&mut self) -> bool {
        let mut b = [0u8; 1];
        matches!(self.0.read(&mut b), Ok(0))
    }
}

/// Logs cycle counts at phase boundaries (host-side profiling only; not part of the journal).
struct CycleLog(u64);
impl niumeta_eth_fin_r0_core::run::Meter for CycleLog {
    fn mark(&mut self, tag: &str) {
        let c = env::cycle_count();
        env::log(&format!("phase {tag} {}", c - self.0));
        self.0 = c;
    }
}

fn main() {
    match niumeta_eth_fin_r0_core::run::run_guest(Stdin(env::stdin()), &mut CycleLog(0)) {
        Ok(pv) => env::commit_slice(&pv),
        Err(e) => panic!("rejected: {:?} ({})", e, e as u16),
    }
}
