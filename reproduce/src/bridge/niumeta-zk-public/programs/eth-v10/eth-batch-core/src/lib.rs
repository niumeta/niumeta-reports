//! # niumeta-zk-eth-batch
//!
//! Shared logic of the two Ethereum-mainnet bridge guests (design 2026-11-08 §6 / §11.5,
//! P1-B `NiuMetaBatchAtm`):
//!
//! | Module | Content | Host-testable |
//! |---|---|---|
//! | [`abi`] | keccak tags, `anchorCommitOf`, `leafHashOf`, keccak leaf Merkle root, PV encoders | yes |
//! | [`leaf`] | Ethereum burn-egress leaf (blake3 tree under `burn_egress_root`) | yes |
//! | [`handoff`] | committee hand-off leaf + endpoint transition rules | yes |
//! | `guest` (feature `guest`) | SP1 stdin readers, 99/129 bridge-witness BLS, hand-off chain | zkVM only |
//!
//! The public-values byte layout is the P1-B contract's (`_decodeBatchPv` / `keepAlive`) and is
//! pinned by golden vectors under `withdrawal-batch/fixtures/` and `keepalive/fixtures/`.
#![no_std]

extern crate alloc;

pub mod abi;
#[cfg(feature = "guest")]
pub mod guest;
pub mod handoff;
pub mod leaf;

/// Highest shard id accepted by `NiuMetaBatchAtm` (`MAX_SHARD_ID`).
pub const MAX_SHARD_ID: u16 = 39;
/// Max leaves per batch (`NiuMetaBatchAtm.MAX_LEAVES`).
pub const MAX_LEAVES: u32 = 4096;
/// Expert exit unbonding (blocks); same constant as `NiuMetaWithdrawalVerifier` /
/// `NiuMetaBatchAtm.EXPERT_EXIT_UNBONDING_BLOCKS`. Upper bound of a hand-off chain's height span.
pub const EXPERT_EXIT_UNBONDING_BLOCKS: u64 = 201_600;
/// Prover-DoS bound on hops per chain (not a safety parameter; the span bound is).
pub const MAX_HANDOFF_HOPS: u32 = 256;
/// Bridge-witness committee size and signing threshold (same as the 6.2.3 guests).
pub const COMMITTEE_SIZE: u32 = 129;
pub const SIGNER_THRESHOLD: u32 = 99;
/// Max shards in one keep-alive proof (40 shards).
pub const MAX_KEEPALIVE_SHARDS: u32 = (MAX_SHARD_ID as u32) + 1;
