// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

/// @notice SP1 Verifier interface (shared by governance / withdrawal ZK verifiers)
/// @dev Mainnet: Succinct Labs official SP1VerifierGroth16 deployment
///      Testnet: SP1VerifierMock (skips real proof verification for local dev)
interface ISP1Verifier {
    /// @notice Verify an SP1 ZK proof
    /// @param programVKey  Program verification key (bound to the compiled ELF)
    /// @param publicValues ABI-encoded public inputs
    /// @param proofBytes   Groth16 proof bytes (on-chain verification gas < 300k)
    function verifyProof(
        bytes32 programVKey,
        bytes calldata publicValues,
        bytes calldata proofBytes
    ) external view;
}

/// @notice SP1 Verifier with identity hash (Succinct v6.1.0 Groth16)
/// @dev Constructor gate: NiuMetaStateVerifier / NiuMetaWithdrawalVerifier require
///      `VERIFIER_HASH() == EXPECTED_SP1_VERIFIER_HASH`. This is **fat-finger protection only** —
///      a hostile contract can return the constant. Real deploy control is the deploy-script
///      bytecode / extcodehash comparison against the Succinct Groth16 verifier artifact
///      (see `vendor/sp1-contracts-v6.1.0` + phase0 checklist). Does **not** stop a mock /
///      Gateway router that lies about its hash.
interface ISP1VerifierWithHash is ISP1Verifier {
    /// @notice Returns the hash of the verifier bytecode / circuit family
    function VERIFIER_HASH() external pure returns (bytes32);
}
