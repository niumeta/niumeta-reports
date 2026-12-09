//! P3-B (V1.1) inbound Ethereum finality incremental guest — **SP1 implementation (A)**, E tier only.
//!
//! Normative source: `docs/交接班/节点/bridge-eth-p3/P3-B-以太坊终局增量guest规格.md` V1.1 (A v2 merged from
//! M0e §1; deterministic lazy view rule §2.1; BLS semantics §2.5.1). Status:
//! `docs/交接班/节点/bridge-eth-p3/P3-M1-SP1入金guest实现.md`.
#![no_std]
extern crate alloc;

pub mod bls;
pub mod err;
pub mod link;
pub mod params;
pub mod pv;
pub mod sha;
pub mod ssz;
pub mod table;
pub mod verify;
pub mod wire;

pub use err::Error;
pub use verify::verify;

/// SP1 cycle-tracker marker (guest with feature `cycle-trackers` only; no-op otherwise).
#[inline(always)]
pub fn mark(_n: &str, _start: bool) {
    #[cfg(all(target_os = "zkvm", feature = "cycle-trackers"))]
    {
        extern crate std;
        if _start {
            std::println!("cycle-tracker-report-start: {}", _n);
        } else {
            std::println!("cycle-tracker-report-end: {}", _n);
        }
    }
}

/// Indexed cycle-tracker marker (`<prefix><j:03>`), for per-link cost distributions.
#[inline(always)]
pub fn mark_idx(_prefix: &str, _j: u32, _start: bool) {
    #[cfg(all(target_os = "zkvm", feature = "cycle-trackers"))]
    {
        let n = alloc::format!("{}{:03}", _prefix, _j);
        mark(&n, _start);
    }
}
