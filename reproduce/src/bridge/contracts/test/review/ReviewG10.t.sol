// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

// Independent security review of G-10 (NiuMetaGovernanceExecutor, 37b7992d0) and the atm split
// (9206df0e8), 2026-11-09, T3. PoCs turned into REGRESSIONS after the G10 fix batch (M1 / L1 / L2 / L3);
// G10-M2 stays a labelled residual (awaits user ruling). Reuses the executor test harness (real vault / atm / pause authority);
// NOTE: inheriting re-runs the 19 harness tests under this contract name as well.
// Run: forge test --match-contract ReviewG10Test --out out-review --cache-path cache-review
//      (add --evm-version prague for real EIP-2537)

import {NiuMetaGovernanceExecutor} from "../../src/Ethereum/NiuMetaGovernanceExecutor.sol";
import {NiuMetaL1Vault} from "../../src/Ethereum/NiuMetaL1Vault.sol";
import {GovernanceExecutorTest} from "../Ethereum/GovernanceExecutor.t.sol";

contract ReviewG10Test is GovernanceExecutorTest {
    /// @notice G10-M1 (a). A queued UNPAUSE is a standing "unpause token" for its 7-day window: it lifts
    ///         ANY pause in force at execution time, including a new pause raised AFTER the DAO decision
    ///         (new alarm, new generation). Anyone can execute it — e.g. bundled with claims.
    /// @dev REGRESSION (fixed): the newer pause bumps `stopNonce` ⇒ the queued lift is stale.
    function test_regress_G10M1_staleUnpause_cannotLiftLaterPause() public {
        _thresholdPause("incident-1", 44);
        NiuMetaGovernanceExecutor.Action memory a = _act(0, 1, 2, address(vault), bytes32(0));
        _queueBy(a, cA, 99); // DAO decided to lift incident-1
        uint64 g0 = vault.pauseGeneration();
        vm.warp(vm.getBlockTimestamp() + 1 days);
        _thresholdPause("incident-2", 44); // a NEW alarm while still paused
        assertGt(vault.pauseGeneration(), g0);
        vm.warp(vm.getBlockTimestamp() + 2 days);
        vm.prank(address(0xBAD));
        vm.expectRevert(NiuMetaGovernanceExecutor.GE_StaleStop.selector);
        ge.execute(a);
        assertTrue(vault.paused(), "incident-2 pause stays");
    }

    /// @notice G10-M1 (b). Same for UNFREEZE: an action queued while the shard was NOT frozen (or for an
    ///         earlier freeze) stays executable for 7 days and lifts a freeze raised afterwards.
    /// @dev REGRESSION (fixed): the later freeze bumps `freezeNonce[1]` ⇒ the queued lift is stale.
    function test_regress_G10M1_staleUnfreeze_cannotLiftLaterFreeze() public {
        NiuMetaGovernanceExecutor.Action memory a = _act(0, 1, 4, address(atm), bytes32(uint256(1)));
        _queueBy(a, cA, 99);
        vm.warp(vm.getBlockTimestamp() + 3 days);
        _freeze(1); // watchers freeze shard 1 for a new reason
        assertTrue(atm.isFrozen(1));
        vm.prank(address(0xBAD));
        vm.expectRevert(NiuMetaGovernanceExecutor.GE_StaleStop.selector);
        ge.execute(a);
        assertTrue(atm.isFrozen(1));
    }

    /// @notice G10-M2. If every anchor of the current atm is past the stop-rights window, no committee is
    ///         acceptable, so the executor can never be authenticated again — no UNPAUSE / UNFREEZE /
    ///         UNHALT / PROPOSE_ATM, ever. The executor is the vault's only governance and the vault is not
    ///         upgradeable: all USDC is locked permanently (before G-10 a D-19 replacement was the escape).
    /// @dev RESIDUAL (G10-M2, awaits user ruling — no fallback implemented): still reproduces.
    function test_residual_G10M2_allAnchorsAgedOut_governanceGoneForever() public {
        vm.warp(deployTime + atm.maxAnchorAge() + atm.anchorDelay() + 1);
        NiuMetaGovernanceExecutor.Action memory a =
            _act(0, 1, 3, address(vault), bytes32(uint256(uint160(address(0xA7A7)))));
        bytes memory cs = _cosignG(0, cA, 129, this.hashOf(a));
        vm.expectRevert(NiuMetaGovernanceExecutor.GE_CommitteeNotAcceptable.selector);
        ge.queue(a, cs);
        NiuMetaGovernanceExecutor.Action memory b = _act(1, 1, 3, address(vault), bytes32(uint256(uint160(address(0xA7A7)))));
        bytes memory csb = _cosignG(1, cB, 129, this.hashOf(b));
        vm.expectRevert(NiuMetaGovernanceExecutor.GE_CommitteeNotAcceptable.selector);
        ge.queue(b, csb);
        vm.expectRevert(NiuMetaL1Vault.L1V_NotGovernance.selector);
        vault.proposeAtm(address(0xA7A7));
    }

    /// @notice G10-L1. REGRESSION (fixed): the higher seq cannot jump over a still-queueable lower one
    ///         (its body carries `prevValidUntil` = the lower record's window); in order, both queue.
    function test_regress_G10L1_seqReorder_cannotKillLowerAction() public {
        _thresholdPause("p", 44);
        NiuMetaGovernanceExecutor.Action memory unp = _act(0, 1, 2, address(vault), bytes32(0));
        bytes memory c1 = _cosignG(0, cA, 99, this.hashOf(unp));
        NiuMetaGovernanceExecutor.Action memory pz = _act(0, 2, 1, address(vault), bytes32(0));
        pz.prevValidUntil = unp.validUntil;
        bytes memory c2 = _cosignG(0, cA, 99, this.hashOf(pz));
        // jumping seq 1 is not allowed while seq 1 is live; seq 2 also only follows 1
        NiuMetaGovernanceExecutor.Action memory pz3 = _act(0, 3, 1, address(vault), bytes32(0));
        pz3.prevValidUntil = pz.validUntil;
        bytes memory c3 = _cosignG(0, cA, 99, this.hashOf(pz3));
        vm.expectRevert(NiuMetaGovernanceExecutor.GE_SeqGap.selector);
        ge.queue(pz3, c3);
        ge.queue(unp, c1);
        ge.queue(pz, c2);
        assertEq(ge.lastSeq(0), 2);
    }

    /// @notice Design note (agent decision ⑤): a FROZEN shard's effective committee governs, including
    ///         UNFREEZE of its own shard. Necessary against Phase-0 lockout, but it means a freeze is not a
    ///         durable stop against a ≥ 99/129-compromised committee (it can lift its own freeze in 3 days).
    function test_note_frozenShardCommittee_unfreezesItself() public {
        _freeze(1);
        NiuMetaGovernanceExecutor.Action memory a = _act(1, 1, 4, address(atm), bytes32(uint256(1)));
        _queueBy(a, cB, 99); // shard 1's own committee, while shard 1 is frozen (lifts freeze nonce 1)
        vm.warp(vm.getBlockTimestamp() + 3 days);
        ge.execute(a);
        assertFalse(atm.isFrozen(1));
    }
}
