// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

/// @title IL1AtmConfig — read-only configuration an atm must expose to be installable (C-11)
/// @notice The vault reads these at proposal / construction and pins them (with the code hashes of
///         the atm and both verifiers) into one config hash re-checked at execution.
interface IL1AtmConfig {
    function vault() external view returns (address);
    function guardAuthority() external view returns (address);
    function sp1Verifier() external view returns (address);
    function riscZeroVerifier() external view returns (address);
    function batchProgramVKey() external view returns (bytes32);
    function keepAliveProgramVKey() external view returns (bytes32);
    function batchImageId() external view returns (bytes32);
    function keepAliveImageId() external view returns (bytes32);
    /// @notice R-L1: must equal the vault's governance.
    function governance() external view returns (address);
    /// @notice R-L1: keccak256(abi.encode(genesisShards, genesisEnds)) of the atm's construction-time
    ///         anchors (they live in storage, so the codehash does not cover them).
    function genesisAnchorsDigest() external view returns (bytes32);
    /// @notice Code-size split (2026-11-09): stateless decoder the atm calls with view calls only
    ///         (`NiuMetaBatchAtmPv`); structurally scanned like a verifier and code-hash pinned.
    function pvCodec() external view returns (address);
}
