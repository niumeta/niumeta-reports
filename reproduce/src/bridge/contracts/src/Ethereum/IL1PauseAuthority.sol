// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

/// @title IL1PauseAuthority — stop-only co-sign check shared by the vault pause and the atm guard (C-1)
/// @notice "Did ≥ THRESHOLD distinct members of an ACCEPTABLE committee sign `bodyHash`?"
/// @dev The committee is not a roster of the authority: it is the **effective** (or, G-4 / U-2, the
///      **previous** effective) anchor committee of one shard of the atm `anchorSource` (the vault
///      passes its current `atm()`, the atm passes itself). The authority has no storage, no owner and
///      no write entry point; the committee follows the anchors automatically (C-1).
///
///      `bodyHash` MUST already bind chain id, the calling contract, the alert id and the validity
///      window (the callers build it); the authority only checks the signature / membership and
///      reports WHICH committee signed so the caller can apply its own rights rules (G-16 / G-4 / U-9).
interface IL1PauseAuthority {
    /// @return status
    ///         0 = quorum reached (valid aggregate signature of ≥ THRESHOLD (44) distinct members);
    ///         1 = committee not acceptable (unknown / neither effective nor previous / too old);
    ///         2 = below threshold (fewer signers than 44).
    ///         Malformed input, a non-member key, a bad membership opening or an invalid
    ///         signature REVERT.
    /// @return shard        shard whose committee signed (meaningful when status == 0)
    /// @return role         `NiuMetaBatchAtm.ROLE_EFFECTIVE` (1) or `ROLE_PREVIOUS` (2) when status == 0
    /// @return signerCount  number of distinct signers (popcount of the verified bitmap) when status == 0
    function checkQuorum(address anchorSource, bytes32 bodyHash, bytes calldata cosign)
        external
        view
        returns (uint8 status, uint16 shard, uint8 role, uint256 signerCount);
}
