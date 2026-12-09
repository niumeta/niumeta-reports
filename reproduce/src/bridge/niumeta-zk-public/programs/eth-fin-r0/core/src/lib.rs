//! NiuMeta inbound Ethereum finality guest, RISC Zero side (P3-B, E tier; M0e §1 accumulator v2).
//!
//! Written from `docs/交接班/节点/bridge-eth-p3/P3-B-以太坊终局增量guest规格.md` and
//! `M0e-累加器只承诺活跃验证人.md` §1 only (D-23 / O-6 independence). Every rule lives here and is
//! executed identically on the host (native tests) and inside the zkVM guest.
//!
//! Module map (P3-B section in brackets):
//! - [`params`]   network parameters, `network_params_digest` (§3.3), fork schedule (§2.7)
//! - [`ssz`]      SSZ merkleization, gindex branches and multiproofs (§2.3, §2.6, §2.7)
//! - [`blsffi`]   the only `unsafe`: value-in / value-out calls into blst
//! - [`bls`]      BLS12-381 POP suite (blst): key validation, signature decoding, batched FastAggregateVerify (§2.5, P-4, P-13)
//! - [`table`]    registry accumulator A v2, member table, rebind, diff (M0e §1.1 / §1.3, P-14..P-16)
//! - [`link`]     FFG link verification and counting (§2.5, P-1..P-3, P-5, P-6), drift bound (§2.4)
//! - [`run`]      the whole proof statement S1..S7 (§1.1) over a witness stream; returns PV bytes 0..402 (§3.1);
//!                [`run::run_guest`] prefixes the 32 B `reimb_recipient` echo (PV 434 B, P3-B V1.2.2)
#![no_std]
#![deny(unsafe_code)]

extern crate alloc;

pub mod bls;
pub mod blsffi;
pub mod error;
pub mod g1acc;
pub mod input;
pub mod link;
pub mod params;
pub mod pv;
pub mod run;
pub mod sha;
pub mod ssz;
pub mod table;
pub mod viewpolicy;

pub use error::{Reject, R};

#[cfg(test)]
mod tests;
