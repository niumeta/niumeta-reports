//! # niumeta-zk-crypto
//!
//! Standard cryptographic primitives for NiuMeta SP1 ZK guest programs. All functions are
//! `no_std`-compatible and depend only on publicly audited crates:
//!
//! | Crate | Algorithm | Purpose |
//! |-------|-----------|---------|
//! | [`blake3`]     | Blake3          | Block-header digest, committee root, Merkle nodes |
//! | [`blst`]       | BLS12-381       | Aggregate signature and PoP verification |
//!
//! ## Module structure
//!
//! | Module | Feature gate | Contents |
//! |--------|-------------|----------|
//! [`hash`]                | *(always)*            | Block-header hashing, committee-root, Merkle hashing |
//! [`bls`]                 | *(always)*            | BLS aggregate-signature verification, PoP verification (blst path) |
//! [`merkle`]              | *(always)*            | Merkle inclusion-proof verification |
//!
//! `src/io.rs` (SP1-stdin helpers) and `src/bls_sp1_precompile.rs` (SP1-precompile BLS) are
//! **not** modules of this crate: they are compiled only by `programs/eth-v10/crypto-v10`
//! against SP1 6.10.0 (see below). The former SP1 `=6.2.3` dependency and `sp1-bls-precompile`
//! feature were retired with the Arbitrum guests (2026-11-17).
//!
//! ## Users
//!
//! The Ethereum withdrawal-batch guest (`programs/eth-v10/withdrawal-batch`) compiles the
//! `hash` / `bls` / `bls_sp1_precompile` / `io` / `merkle` source files of this crate against
//! SP1 6.10.0 through `programs/eth-v10/crypto-v10` (`#[path]` includes, no copy); any change
//! to those files changes that guest's ELF and program vkey. The monorepo uses this crate
//! (host build, no zkVM dependency) for the `hash` / `bls` parity checks.

#![no_std]

extern crate alloc;

pub mod bls;
pub mod hash;
pub mod merkle;
