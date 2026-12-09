// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

// Independent security review of the 6th fix batch (f0c600672, 2026-11-09, T3). Verification probes
// (no new exploitable issue found; these pin the properties checked).
// Run: forge test --match-path 'test/review/ReviewFix6.t.sol' --out out-review --cache-path cache-review

import {NiuMetaBatchAtm} from "../../src/Ethereum/NiuMetaBatchAtm.sol";
import {BatchAtmBase} from "../Ethereum/BatchAtmBase.sol";

contract ReviewFix6AtmTest is BatchAtmBase {
    function _void(NiuMetaBatchAtm.BatchMeta memory m, bytes32 alert) internal {
        _guard(_intent(uint8(3), m.shard, lens.batchMetaHash(atm, m), m.batchSeq, alert), m);
    }

    function _key(NiuMetaBatchAtm.BatchMeta memory m) internal pure returns (uint256) {
        return (uint256(m.shard) << 64) | uint256(m.batchSeq);
    }

    /// @notice Mixed expired / live voids: shard total == Σ per-batch counts at every step; an expired
    ///         batch can only drop ITSELF (once); a live batch cannot be dropped early; unfreeze only once
    ///         the live batch is sealed (or past the latest expiry).
    function test_probe_mixedVoids_bookkeeping() public {
        NiuMetaBatchAtm.Leaf[] memory a = _leaves(5, 10e6, 0, 41);
        pvStatusTime = uint64(_now() - 31 days); // A: already past expiry when voided
        (NiuMetaBatchAtm.BatchMeta memory ma, bytes32[][] memory pa) = _submit(0, 1, 1, a, address(0));
        pvStatusTime = 0;
        _void(ma, keccak256("A"));
        vm.prank(address(gov));
        atm.unfreeze(0); // only A, past expiry

        NiuMetaBatchAtm.Leaf[] memory b = _leaves(3, 10e6, 0, 42);
        (NiuMetaBatchAtm.BatchMeta memory mb, bytes32[][] memory pb) = _submit(0, 2, 1, b, address(0));
        _void(mb, keccak256("B"));
        assertEq(atm.voidUnsealed(0), 8);
        assertEq(atm.batchUnsealed(_key(ma)) + atm.batchUnsealed(_key(mb)), atm.voidUnsealed(0));

        // sealing A's leaves drops A as a whole and never touches B
        NiuMetaBatchAtm.Leaf[] memory two = new NiuMetaBatchAtm.Leaf[](2);
        two[0] = a[0];
        two[1] = a[1];
        atm.sealVoidedLeaves(ma, two, _flat(pa, 0, 2));
        assertEq(atm.batchUnsealed(_key(ma)), 0);
        assertEq(atm.batchUnsealed(_key(mb)), 3);
        assertEq(atm.voidUnsealed(0), 3);
        // double drop: no effect
        NiuMetaBatchAtm.Leaf[] memory none = new NiuMetaBatchAtm.Leaf[](0);
        atm.sealVoidedLeaves(ma, none, new bytes32[](0));
        assertEq(atm.voidUnsealed(0), 3);
        // a live batch cannot be dropped with an empty call
        atm.sealVoidedLeaves(mb, none, new bytes32[](0));
        assertEq(atm.batchUnsealed(_key(mb)), 3);

        vm.prank(address(gov));
        vm.expectRevert(NiuMetaBatchAtm.BA_VoidNotSealed.selector);
        atm.unfreeze(0);
        atm.sealVoidedLeaves(mb, b, _flat(pb, 0, 3));
        assertEq(atm.voidUnsealed(0), 0);
        vm.prank(address(gov));
        atm.unfreeze(0);
        assertTrue(vault.withdrawalVoided(b[0].withdrawalId));
    }

    /// @notice F5-L2 boundary: with a matured, unpromoted pending the base committee keeps rights for
    ///         exactly PREV_GRACE (1 h) past the horizon and loses them right after; without a matured
    ///         pending no grace applies.
    function test_probe_effectiveGrace_boundary() public {
        NiuMetaBatchAtm.Endpoint memory e1 = eps[0][1];
        uint256 t0 = _now();
        uint256 horizon = atm.maxAnchorAge() + atm.anchorDelay();
        // no pending: rights end at the horizon
        vm.warp(t0 + horizon + 1);
        assertEq(atm.committeeRole(0, cur[0], e1), uint8(0));
    }

    function test_probe_effectiveGrace_withMaturedPending() public {
        NiuMetaBatchAtm.Endpoint memory e1 = eps[0][1];
        uint256 t0 = _now();
        uint256 horizon = atm.maxAnchorAge() + atm.anchorDelay();
        vm.warp(t0 + atm.maxAnchorAge() - 1 hours);
        _keepAlive1(0, 2); // pending matures exactly at t0 + horizon
        assertEq(uint256(curV[0].pendReadyAt), t0 + horizon);
        vm.warp(t0 + horizon + 1 hours);
        assertEq(atm.committeeRole(0, cur[0], e1), uint8(1), "inside grace");
        vm.warp(t0 + horizon + 1 hours + 1);
        assertEq(atm.committeeRole(0, cur[0], e1), uint8(0), "grace over");
        // unbonding fence: grace end stays below the unbonding period by >= margin - 1 h
        assertLe(horizon + 1 hours + 23 hours, atm.UNBONDING_SECONDS());
    }
}
