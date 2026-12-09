// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {Vm} from "forge-std/Test.sol";
import {NiuMetaBatchAtm} from "../../src/Ethereum/NiuMetaBatchAtm.sol";
import {NiuMetaGovernanceExecutor} from "../../src/Ethereum/NiuMetaGovernanceExecutor.sol";
import {GovernanceExecutorTest} from "./GovernanceExecutor.t.sol";

/// @notice Audit H-2 (2026-11-11) regression, option B (user ruling 2026-11-11): a freeze stops claims and
///         batch submission only; committee hand-off (pending → maturity → promotion) continues on a frozen
///         shard, so a 44/129 minority that re-stops every 3 days (making every queued UNPAUSE / UNFREEZE stale,
///         G10-M1 unchanged) can no longer let the anchors age out (K-1) and kill governance for good.
///         Scenario of the audit PoC: 44 members of shard 0's committee (cA) attack; the honest DAO signs with
///         shard 1's committee (cB, 99). Runs with real EIP-2537 under Prague (stand-ins under cancun).
///         Inherits the executor harness (its tests re-run under this contract name as well).
contract FrozenShardHandoffTest is GovernanceExecutorTest {
    mapping(uint16 => NiuMetaBatchAtm.Endpoint) internal pendEnd;
    uint64 internal daoSeq;

    /// @dev Same-committee keep-alive of `s` with a NEW epoch on the normal pending path
    ///      (committee_unchanged = 0): promotes a matured pending (tracked in `ends`), creates the next pending.
    function _ka(uint16 s) internal {
        NiuMetaBatchAtm.AnchorView memory v = codec.unpackAnchor(sts[s]);
        if (v.pendCommit != bytes32(0) && vm.getBlockTimestamp() >= v.pendReadyAt) ends[s] = pendEnd[s];
        NiuMetaBatchAtm.Endpoint memory cur = ends[s];
        uint64 ep = (v.pendEpoch > cur.epoch ? v.pendEpoch : cur.epoch) + 1;
        NiuMetaBatchAtm.Endpoint memory nx = NiuMetaBatchAtm.Endpoint({
            epoch: ep,
            committeeRoot: cur.committeeRoot,
            pkRoot: cur.pkRoot,
            startHeight: ep * 1000,
            startTime: uint64(vm.getBlockTimestamp())
        });
        bytes memory pv = abi.encodePacked(
            keccak256("NiuMeta_EthAnchorKeepAlive_v3"), bytes32(uint256(0x0302)), bytes32(uint256(1)), keccak256("net"),
            bytes32(uint256(uint160(address(atm)))), bytes32(uint256(1))
        );
        pv = abi.encodePacked(
            pv, bytes32(uint256(s)), lens.anchorCommitOf(atm, s, cur), bytes32(uint256(cur.startHeight)),
            bytes32(uint256(nx.epoch)), nx.committeeRoot, nx.pkRoot, bytes32(uint256(nx.startHeight)),
            bytes32(uint256(nx.startTime)), bytes32(0), bytes32(0), bytes32(vm.getBlockTimestamp()), bytes32(0)
        );
        sp1.approve(keccak256("kv"), pv);
        r0.approve(keccak256("ki"), pv);
        NiuMetaBatchAtm.AnchorState[] memory a = new NiuMetaBatchAtm.AnchorState[](1);
        a[0] = sts[s];
        vm.recordLogs();
        atm.keepAlive("ok", "r0ok", pv, a);
        Vm.Log[] memory logs = vm.getRecordedLogs();
        for (uint256 i = 0; i < logs.length; i++) {
            if (logs[i].topics[0] == NiuMetaBatchAtm.AnchorUpdated.selector) {
                sts[s] = abi.decode(logs[i].data, (NiuMetaBatchAtm.AnchorState));
            }
        }
        assertEq(keccak256(abi.encode(sts[s])), atm.anchorHash(s));
        pendEnd[s] = nx;
    }

    /// @dev The attacker (44 of cA, shard 0's committee) stops everything again: vault pause + freeze of both shards.
    function _attack(uint256 round) internal {
        _thresholdPause(keccak256(abi.encode("attack", round)), 44);
        _freeze(0);
        _freeze(1);
    }

    function _daoQueue(uint8 kind, address target, bytes32 arg) internal returns (NiuMetaGovernanceExecutor.Action memory a) {
        a = this.extQueue(kind, target, arg);
    }

    // Each heavy step runs in its own call frame (memory is released afterwards; one 15-day scenario in a single
    // frame would hit the quadratic memory-expansion cost of the co-signature builders).
    function extQueue(uint8 kind, address target, bytes32 arg) external returns (NiuMetaGovernanceExecutor.Action memory a) {
        a = _act(1, ++daoSeq, kind, target, arg);
        _queueBy(a, cB, 99);
    }

    function extKa(uint16 s) external {
        _ka(s);
    }

    function extAttack(uint256 round) external {
        _attack(round);
    }

    /// @notice The audit PoC with B in place: 5 attack rounds (15 days > the 13-day age fence). Every queued
    ///         lift goes stale (G10-M1 unchanged), but anchors keep advancing on the frozen shards, so governance
    ///         stays alive throughout (incl. the H-1 PROPOSE_ATM path) and the vault / shards recover as soon as
    ///         the minority stops re-stopping.
    function test_h2_repeatedStops_anchorsKeepAdvancing_vaultRecovers() public {
        uint256 t0 = vm.getBlockTimestamp();
        this.extAttack(0);
        assertTrue(vault.paused() && atm.isFrozen(0) && atm.isFrozen(1));
        NiuMetaGovernanceExecutor.Action memory propose;
        NiuMetaBatchAtm newAtm;
        for (uint256 r = 1; r <= 5; r++) {
            // honest DAO (shard 1, 99) queues the lifts of the CURRENT stops
            NiuMetaGovernanceExecutor.Action memory unp = _daoQueue(2, address(vault), NOARG);
            NiuMetaGovernanceExecutor.Action memory unf1 = _daoQueue(4, address(atm), bytes32(uint256(1)));
            if (r == 3) {
                uint16[] memory shards = new uint16[](1);
                shards[0] = 1;
                NiuMetaBatchAtm.Endpoint[] memory es = new NiuMetaBatchAtm.Endpoint[](1);
                es[0] = ends[1];
                newAtm = new NiuMetaBatchAtm(_params(address(vault)), shards, es);
                propose = _daoQueue(3, address(vault), bytes32(uint256(uint160(address(newAtm)))));
            }
            // keepers keep both frozen shards' anchors young (H-2: hand-off continues while frozen): each
            // keep-alive promotes the previous round's matured pending and creates the next one
            this.extKa(0);
            this.extKa(1);
            vm.warp(vm.getBlockTimestamp() + 3 days - 1 hours);
            this.extAttack(r); // re-stop just before the lifts become executable
            vm.warp(vm.getBlockTimestamp() + 1 hours);
            vm.expectRevert(NiuMetaGovernanceExecutor.GE_StaleStop.selector);
            ge.execute(unp);
            vm.expectRevert(NiuMetaGovernanceExecutor.GE_StaleStop.selector);
            ge.execute(unf1);
            if (r == 3) {
                // the D-19 escape path executes under attack (H-1: one scan per transaction)
                ge.execute(propose);
                assertEq(vault.pendingAtm(), address(newAtm));
            }
            assertTrue(atm.isFrozen(0) && atm.isFrozen(1), "still frozen");
            // anchors advanced although frozen: the honest committee stays EFFECTIVE (age fence never reached)
            assertEq(atm.committeeRole(1, sts[1], ends[1]), 1, "shard 1 committee effective");
            assertEq(atm.committeeRole(0, sts[0], ends[0]), 1, "shard 0 committee effective");
            assertEq(ends[1].epoch, r, "one promotion per round while frozen");
        }
        assertGt(vm.getBlockTimestamp() - t0, atm.maxAnchorAge() + atm.anchorDelay(), "past the original fence");
        // the minority stops: one quiet timelock later everything is lifted
        NiuMetaGovernanceExecutor.Action memory u = _daoQueue(2, address(vault), NOARG);
        NiuMetaGovernanceExecutor.Action memory f0 = _daoQueue(4, address(atm), bytes32(uint256(0)));
        NiuMetaGovernanceExecutor.Action memory f1 = _daoQueue(4, address(atm), bytes32(uint256(1)));
        this.extKa(0);
        this.extKa(1);
        vm.warp(vm.getBlockTimestamp() + 3 days);
        ge.execute(u);
        ge.execute(f0);
        ge.execute(f1);
        assertFalse(vault.paused());
        assertFalse(atm.isFrozen(0) || atm.isFrozen(1));
    }

    /// @notice A pending hand-off created while frozen stays a pending (its committee has no rights), is voidable
    ///         by the shard's committee, and its commitment can never come back.
    function test_h2_frozenPending_voidable_noRights() public {
        _freeze(0);
        _ka(0); // pending (e.g. a suspicious hand-off) on the frozen shard
        NiuMetaBatchAtm.AnchorView memory v = codec.unpackAnchor(sts[0]);
        assertTrue(v.pendCommit != bytes32(0));
        assertEq(atm.committeeRole(0, sts[0], pendEnd[0]), 0, "pending committee has no stop / governance right");
        NiuMetaBatchAtm.GuardIntent memory it = NiuMetaBatchAtm.GuardIntent({
            alertId: keccak256("h2-void"),
            validAfter: uint64(vm.getBlockTimestamp() - 1),
            validBefore: uint64(vm.getBlockTimestamp() + 600),
            action: 2,
            shard: 0,
            target: v.pendCommit,
            targetSeq: v.seq
        });
        NiuMetaBatchAtm.BatchMeta memory m;
        atm.guardWithThreshold(it, _cosign(0, cA, 44, lens.guardIntentBodyHash(atm, it)), sts[0], m);
        assertTrue(atm.voidedTransition(uint256(v.pendCommit)));
        assertTrue(atm.voidedTransition(lens.batchKey(atm, 0, v.seq)));
    }
}
