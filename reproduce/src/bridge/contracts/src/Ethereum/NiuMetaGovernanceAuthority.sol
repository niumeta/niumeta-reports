// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {NiuMetaPauseAuthority} from "./NiuMetaPauseAuthority.sol";

/// @title NiuMetaGovernanceAuthority — the pause authority's verifier with a GOVERNANCE-only BLS DST (G10-L3)
/// @notice Identical opening / aggregation / pairing code and the same committee source (`committeeRole` of
///         the atm passed in); only the RFC 9380 hash-to-curve DST differs. The governance executor holds
///         this instance as its immutable authority, so a 44/129 stop co-signature (pause DST) can never be a
///         governance co-signature and vice versa, whatever digest an off-chain signer is shown. Stateless,
///         no owner, no constructor argument.
contract NiuMetaGovernanceAuthority is NiuMetaPauseAuthority {
    bytes public constant GOV_DST = "NIUMETA_ETH_L1_GOV_V1_20261109_BLS_SIG";

    function _dst() internal pure override returns (bytes memory) {
        return GOV_DST;
    }
}
