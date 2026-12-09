// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

// Independent security review PoCs (2026-11-09, T3). Not part of the normative test suite.
// Run: forge test --match-path 'test/review/ReviewAtm.t.sol' --out out-review --cache-path cache-review

import {NiuMetaBatchAtm} from "../../src/Ethereum/NiuMetaBatchAtm.sol";
import {BatchAtmBase} from "../Ethereum/BatchAtmBase.sol";

contract ReviewAtmTest is BatchAtmBase {
    NiuMetaBatchAtm.BatchMeta internal none;

    function _freeze0() internal {
        NiuMetaBatchAtm.GuardIntent memory it = _intent(uint8(1), 0, bytes32(0), 0, keccak256("freeze"));
        _guard(it, none);
        assertTrue(atm.isFrozen(0));
    }

    /// @dev Same-root endpoint (static committee hand-off, G-5): epoch / height / time advance only.
    function _sameRoot(uint16 shard, uint64 e) internal {
        NiuMetaBatchAtm.Endpoint memory g = eps[shard][1];
        eps[shard][e] = NiuMetaBatchAtm.Endpoint({
            epoch: e,
            committeeRoot: g.committeeRoot,
            pkRoot: g.pkRoot,
            startHeight: e * 1000,
            startTime: uint64(_now())
        });
    }

    /// @notice Control (R-L3 window): a frozen shard whose anchor is not refreshed loses its stop
    ///         authority after maxAnchorAge + anchorDelay (= UNBONDING − margin).
    function test_control_frozenShard_noRefresh_roleExpires() public {
        _freeze0();
        vm.warp(_now() + atm.maxAnchorAge() + atm.anchorDelay() + 1);
        assertEq(atm.committeeRole(0, cur[0], eps[0][1]), uint8(0));
    }

    /// @notice Residual of R-H1 (atm half, documented): U-7 in-place refresh keeps a frozen shard's
    ///         committee EFFECTIVE as long as it can sign same-root hand-offs (needs ≥ 99/129 keys —
    ///         the same bound under which the vault's 99/129 3rd-void threshold no longer protects).
    ///         Below 99 keys the vault side (ReviewVault R-H1 regression) lets the 3rd D-19 proposal through.
    function test_residual_frozenShard_selfRefresh_needs99Keys() public {
        _freeze0();
        uint256 maxAge = atm.maxAnchorAge();
        uint64 e = 1;
        for (uint256 i = 0; i < 5; i++) {
            vm.warp(_now() + maxAge - 1 hours);
            e++;
            _sameRoot(0, e);
            _keepAlive1(0, e);
            assertTrue(atm.isFrozen(0));
        }
        assertEq(atm.committeeRole(0, cur[0], eps[0][e]), uint8(1));
    }

    /// @notice R-L2 regression: status_time more than 15 min ahead of Ethereum time is rejected, so a
    ///         "future" halt proof cannot be replayed after a governance unhalt.
    function test_regress_RL2_futureStatusTime_rejected() public {
        kaFlags = 1;
        kaStatusTime = uint64(_now() + 2 days);
        uint16[] memory s = new uint16[](1);
        uint64[] memory ep = new uint64[](1);
        ep[0] = 1;
        bytes memory pv = _kaPv(s, ep);
        NiuMetaBatchAtm.AnchorState[] memory sts = _states(s);
        vm.expectRevert(NiuMetaBatchAtm.BA_StatusFromFuture.selector);
        atm.keepAlive("ok", R0OK, pv, sts);
        // within the skew bound it is accepted
        kaStatusTime = uint64(_now() + 15 minutes);
        pv = _kaPv(s, ep);
        atm.keepAlive("ok", R0OK, pv, sts);
        assertTrue(atm.halted());
        // batch path too
        pvFlags = 1;
        pvStatusTime = uint64(_now() + 1 hours);
        (bytes memory bpv,) = _batchPv(0, 1, 1, _leaves(1, 10e6, 0, 5), address(0));
        vm.expectRevert(NiuMetaBatchAtm.BA_StatusFromFuture.selector);
        atm.submitBatch("ok", R0OK, bpv, cur[0]);
    }

    /// @notice I-1 regression: isFrozen is false for shard ids outside 0..39 (no halt-bit aliasing).
    function test_regress_I1_isFrozen_outOfRange() public {
        kaFlags = 1;
        uint16[] memory s = new uint16[](1);
        uint64[] memory ep = new uint64[](1);
        ep[0] = 1;
        bytes memory pv = _kaPv(s, ep);
        atm.keepAlive("ok", R0OK, pv, _states(s));
        assertTrue(atm.halted());
        assertFalse(atm.isFrozen(112));
    }

    /// @notice R-M3 regression: VOID_BATCH is permanent. The shard cannot be unfrozen until the voided
    ///         leaves are sealed into the vault's void set; afterwards the same leaves re-proved under a
    ///         new batch_seq are refused by the vault (claim) or skipped (claimMany), on any atm.
    function test_regress_RM3_voidBatch_permanent() public {
        NiuMetaBatchAtm.Leaf[] memory ls = _leaves(3, 100e6, 0, 77);
        (NiuMetaBatchAtm.BatchMeta memory m, bytes32[][] memory pr) = _submit(0, 1, 1, ls, address(0));
        vm.warp(_now() + 1 hours);
        atm.claim(m, ls[2], 0, pr[2]); // one leaf already claimed before the void
        bytes32 c = lens.batchMetaHash(atm, m);
        NiuMetaBatchAtm.GuardIntent memory it = _intent(uint8(3), 0, c, m.batchSeq, keccak256("void"));
        _guard(it, m);
        assertEq(atm.voidUnsealed(0), 2, "claimed leaf not counted");

        vm.prank(address(gov));
        vm.expectRevert(NiuMetaBatchAtm.BA_VoidNotSealed.selector);
        atm.unfreeze(0);

        // anyone seals (chunked); a bad path is refused; repeats are skipped
        NiuMetaBatchAtm.Leaf[] memory one = new NiuMetaBatchAtm.Leaf[](1);
        one[0] = ls[0];
        bytes32[] memory bad = _flat(pr, 1, 1);
        vm.expectRevert(NiuMetaBatchAtm.BA_BadMerklePath.selector);
        atm.sealVoidedLeaves(m, one, bad);
        vm.prank(address(0xBEEF));
        atm.sealVoidedLeaves(m, one, _flat(pr, 0, 1));
        atm.sealVoidedLeaves(m, one, _flat(pr, 0, 1)); // already sealed: no-op
        assertEq(atm.voidUnsealed(0), 1);
        atm.sealVoidedLeaves(m, ls, _flat(pr, 0, 3)); // seals ls[1]; ls[0] / ls[2] skipped
        assertEq(atm.voidUnsealed(0), 0);
        assertTrue(vault.withdrawalVoided(ls[0].withdrawalId));
        assertTrue(vault.withdrawalVoided(ls[1].withdrawalId));
        assertFalse(vault.withdrawalVoided(ls[2].withdrawalId), "paid leaf stays paid, not voided");
        // sealing an unknown / live batch is refused
        NiuMetaBatchAtm.BatchMeta memory other = abi.decode(abi.encode(m), (NiuMetaBatchAtm.BatchMeta));
        other.batchSeq = 99;
        vm.expectRevert(NiuMetaBatchAtm.BA_NotVoided.selector);
        atm.sealVoidedLeaves(other, one, _flat(pr, 0, 1));

        vm.prank(address(gov));
        atm.unfreeze(0);
        // re-prove the same leaves under a new batch_seq: never payable
        (NiuMetaBatchAtm.BatchMeta memory m2, bytes32[][] memory pr2) = _submit(0, 2, 1, ls, address(0));
        vm.warp(_now() + 1 hours);
        vm.expectRevert(bytes("voided"));
        atm.claim(m2, ls[0], 0, pr2[0]);
        uint256[] memory fees = new uint256[](3);
        assertEq(atm.claimMany(m2, ls, fees, _flat(pr2, 0, 3)), 0, "voided + paid leaves skipped");
        assertEq(usdc.balanceOf(ls[0].recipient), 0);
    }

    /// @notice R-L3 regression: the base committee keeps stop rights (incl. VOID_PENDING) until its
    ///         pending matures, and after promotion the old committee is a usable PREVIOUS committee.
    function test_regress_RL3_noGuardGap() public {
        NiuMetaBatchAtm.Endpoint memory e1 = eps[0][1];
        vm.warp(_now() + atm.maxAnchorAge() - 1 hours);
        _keepAlive1(0, 2);
        uint64 readyAt = curV[0].pendReadyAt;
        vm.warp(_now() + 2 hours);
        assertLt(_now(), uint256(readyAt));
        assertEq(atm.committeeRole(0, cur[0], e1), uint8(1), "base committee can still void the pending");
        vm.warp(uint256(readyAt));
        kaSealed = 1;
        _keepAlive1(0, 2);
        assertEq(curV[0].prevCommit, lens.anchorCommitOf(atm, 0, e1));
        assertEq(atm.committeeRole(0, cur[0], e1), uint8(2), "previous committee usable (at the horizon edge)");
    }
}
