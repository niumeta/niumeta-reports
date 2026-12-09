//! `niumeta-zk-crypto` compiled against SP1 6.10.0.
//!
//! Every module below is the **unmodified** source file of
//! `niumeta-zk-public/crates/niumeta-zk-crypto/src/` (included with `#[path]`), so the BLS,
//! committee-root, bridge-attestation and Blake3-Merkle logic is byte-for-byte the code the
//! production 6.2.3 guests run. Only the SP1 crate versions differ (see workspace Cargo.toml).
//! The `keccak` module is deliberately not included: Ethereum-side keccak lives in
//! `niumeta-zk-eth-batch::abi`.
#![no_std]

extern crate alloc;

#[path = "../../../../crates/niumeta-zk-crypto/src/bls.rs"]
pub mod bls;
#[cfg(feature = "sp1-bls-precompile")]
#[path = "../../../../crates/niumeta-zk-crypto/src/bls_sp1_precompile.rs"]
pub mod bls_sp1_precompile;
#[path = "../../../../crates/niumeta-zk-crypto/src/hash.rs"]
pub mod hash;
#[path = "../../../../crates/niumeta-zk-crypto/src/io.rs"]
pub mod io;
#[path = "../../../../crates/niumeta-zk-crypto/src/merkle.rs"]
pub mod merkle;
