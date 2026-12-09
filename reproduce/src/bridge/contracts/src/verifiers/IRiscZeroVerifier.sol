// SPDX-License-Identifier: Apache-2.0
pragma solidity 0.8.24;

/// @notice Minimal RISC Zero verifier interface (D-26: second, independent zkVM proof on the
///         Ethereum-mainnet withdrawal side).
/// @dev Source: RISC Zero `risc0-ethereum` repository, `contracts/src/IRiscZeroVerifier.sol`, release
///      line paired with `risc0-zkvm` **3.0.6** (design §14.1 pin). Only the `verify` entry point is
///      redeclared here (the `Receipt` struct / `verifyIntegrity` are unused by NiuMeta). NOT vendored
///      yet: the real `RiscZeroGroth16Verifier` source + creation bytecode vendor, hash pin and
///      `G-ZK-VERIFIER-VENDOR-PIN` coverage belong to P3-C. The selector
///      `verify(bytes,bytes32,bytes32)` MUST be re-checked against the vendored source then.
///
///      Semantics (official): reverts unless `seal` is a valid proof that the guest with image id
///      `imageId` executed and committed a journal whose SHA-256 is `journalDigest`
///      (`journalDigest = sha256(journal)`). Returns nothing on success.
///
///      Deployment rule (design §14.7 / §5.5): the address bound into `NiuMetaBatchAtm` MUST be an
///      immutable, version-pinned `RiscZeroGroth16Verifier` deployment — NEVER the upgradeable
///      `RiscZeroVerifierRouter` / emergency-stop wrapper (an upgradable verifier would let a third
///      party swap the soundness assumption under an immutable contract).
interface IRiscZeroVerifier {
    function verify(bytes calldata seal, bytes32 imageId, bytes32 journalDigest) external view;
}
