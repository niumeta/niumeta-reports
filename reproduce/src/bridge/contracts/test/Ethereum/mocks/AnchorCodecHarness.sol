// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {NiuMetaBatchAtm, NiuMetaAnchorCodec} from "../../../src/Ethereum/NiuMetaBatchAtm.sol";

/// @notice Exposes the atm's anchor-preimage codec (internal library, inlined in the atm) to tests and
///         tooling.
contract AnchorCodecHarness {
    function packAnchor(NiuMetaBatchAtm.AnchorView memory v) external pure returns (NiuMetaBatchAtm.AnchorState memory) {
        return NiuMetaAnchorCodec.packAnchor(v);
    }

    function unpackAnchor(NiuMetaBatchAtm.AnchorState memory s) external pure returns (NiuMetaBatchAtm.AnchorView memory) {
        return NiuMetaAnchorCodec.unpackAnchor(s);
    }
}
