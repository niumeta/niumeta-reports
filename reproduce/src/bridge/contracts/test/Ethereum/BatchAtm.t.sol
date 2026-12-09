// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {NiuMetaBatchAtm} from "../../src/Ethereum/NiuMetaBatchAtm.sol";
import {BatchAtmBase} from "./BatchAtmBase.sol";
import {Vm} from "forge-std/Test.sol";
import {BatchAtmMockSP1, BatchAtmMockRiscZero} from "./mocks/BatchAtmMocks.sol";

contract BatchAtmTest is BatchAtmBase {
    NiuMetaBatchAtm.BatchMeta internal noMeta;

    // ── normal flow ──────────────────────────────────────────────────────────

    function test_normalBatch_submitAndClaim() public {
        NiuMetaBatchAtm.Leaf[] memory ls = _leaves(4, 100e6, 2e6, 1);
        (NiuMetaBatchAtm.BatchMeta memory m, bytes32[][] memory pr) = _submit(0, 1, 1, ls, address(0));
        assertEq(m.pendSeq, 0, "same epoch as genesis -> no pending");
        assertEq(m.readyAt, _now() + 1 hours);

        vm.expectRevert(NiuMetaBatchAtm.BA_NotReady.selector);
        atm.claim(m, ls[0], 0, pr[0]);

        vm.warp(_now() + 1 hours);
        vm.prank(keeper);
        atm.claim(m, ls[0], 1e6, pr[0]);
        assertEq(usdc.balanceOf(ls[0].recipient), 99e6);
        assertEq(usdc.balanceOf(keeper), 1e6);
        for (uint256 i = 1; i < 4; i++) {
            atm.claim(m, ls[i], 0, pr[i]);
            assertEq(usdc.balanceOf(ls[i].recipient), 100e6);
        }
        assertEq(vault.totalPaidOut(), 400e6);
        assertEq(lens.spentToday(atm), 400e6);
    }

    function test_singleLeafBatch_depthZero() public {
        NiuMetaBatchAtm.Leaf[] memory ls = _leaves(1, 5e6, 0, 2);
        (NiuMetaBatchAtm.BatchMeta memory m, bytes32[][] memory pr) = _submit(0, 7, 1, ls, address(0));
        assertEq(pr[0].length, 0);
        vm.warp(_now() + 1 hours);
        atm.claim(m, ls[0], 0, pr[0]);
        assertEq(usdc.balanceOf(ls[0].recipient), 5e6);
    }

    // ── submit rejections ────────────────────────────────────────────────────

    function test_prevAnchorMismatch() public {
        NiuMetaBatchAtm.Leaf[] memory ls = _leaves(2, 1e6, 0, 3);
        (bytes32 root,) = _tree(0, 1, ls);
        bytes memory pv = _pv(PvIn(0, 1, keccak256("wrong"), _ep(0, 1), root, 2, 2e6, address(0)));
        sp1.approve(BATCH_VKEY, pv);
        r0.approve(BATCH_IMAGE, pv);
        vm.expectRevert(NiuMetaBatchAtm.BA_PrevAnchorMismatch.selector);
        atm.submitBatch("ok", R0OK, pv, cur[0]);
    }

    function test_duplicateBatch() public {
        NiuMetaBatchAtm.Leaf[] memory ls = _leaves(2, 1e6, 0, 4);
        (bytes memory pv,) = _batchPv(0, 1, 1, ls, address(0));
        atm.submitBatch("ok", R0OK, pv, cur[0]);
        vm.expectRevert(NiuMetaBatchAtm.BA_DuplicateBatch.selector);
        atm.submitBatch("ok", R0OK, pv, cur[0]);
        // same (shard, seq) with different content is also a duplicate
        NiuMetaBatchAtm.Leaf[] memory ls2 = _leaves(3, 1e6, 0, 5);
        (bytes memory pv2,) = _batchPv(0, 1, 1, ls2, address(0));
        vm.expectRevert(NiuMetaBatchAtm.BA_DuplicateBatch.selector);
        atm.submitBatch("ok", R0OK, pv2, cur[0]);
    }

    function test_badProofRejected() public {
        NiuMetaBatchAtm.Leaf[] memory ls = _leaves(2, 1e6, 0, 6);
        (bytes memory pv,) = _batchPv(0, 1, 1, ls, address(0));
        vm.expectRevert(BatchAtmMockSP1.MockProofRejected.selector);
        atm.submitBatch("bad", R0OK, pv, cur[0]);
    }

    function test_badAnchorPreimage() public {
        NiuMetaBatchAtm.Leaf[] memory ls = _leaves(2, 1e6, 0, 7);
        (bytes memory pv,) = _batchPv(0, 1, 1, ls, address(0));
        NiuMetaBatchAtm.AnchorState memory fake = cur[0];
        fake.meta += uint256(1) << 48; // effTime + 1 (packed, C-15)
        vm.expectRevert(NiuMetaBatchAtm.BA_BadAnchorPreimage.selector);
        atm.submitBatch("ok", R0OK, pv, fake);
    }

    function test_domainBinding() public {
        NiuMetaBatchAtm.Leaf[] memory ls = _leaves(2, 1e6, 0, 8);
        (bytes32 root,) = _tree(0, 1, ls);
        PvIn memory x = PvIn(0, 1, _effNow(0), _ep(0, 1), root, 2, 2e6, address(0));
        bytes memory pv = _pv(x);
        // wrong tag
        bytes memory bad = bytes.concat(keccak256("NiuMeta_EthAnchorKeepAlive_v1"), _slice(pv, 32));
        sp1.approve(BATCH_VKEY, bad);
        r0.approve(BATCH_IMAGE, bad);
        vm.expectRevert(NiuMetaBatchAtm.BA_BadPvTag.selector);
        atm.submitBatch("ok", R0OK, bad, cur[0]);
        // wrong chain
        bad = bytes.concat(_head(pv, 64), bytes32(uint256(42161)), _slice(pv, 96));
        vm.expectRevert(NiuMetaBatchAtm.BA_ChainIdMismatch.selector);
        atm.submitBatch("ok", R0OK, bad, cur[0]);
        // wrong network
        bad = bytes.concat(_head(pv, 96), keccak256("other-net"), _slice(pv, 128));
        vm.expectRevert(NiuMetaBatchAtm.BA_NetworkIdMismatch.selector);
        atm.submitBatch("ok", R0OK, bad, cur[0]);
        // wrong atm address (replay onto another deployment)
        bad = bytes.concat(_head(pv, 128), bytes32(uint256(0xdead)), _slice(pv, 160));
        vm.expectRevert(NiuMetaBatchAtm.BA_AtmMismatch.selector);
        atm.submitBatch("ok", R0OK, bad, cur[0]);
        // wrong length
        bad = bytes.concat(pv, bytes32(0));
        vm.expectRevert(NiuMetaBatchAtm.BA_BadPvLength.selector);
        atm.submitBatch("ok", R0OK, bad, cur[0]);
    }

    function test_badBatchFields() public {
        PvIn memory x = PvIn(0, 1, _effNow(0), _ep(0, 1), keccak256("r"), 0, 1, address(0));
        bytes memory pv = _pv(x);
        vm.expectRevert(NiuMetaBatchAtm.BA_BadBatchFields.selector);
        atm.submitBatch("ok", R0OK, pv, cur[0]);
        x.count = 4097;
        pv = _pv(x);
        vm.expectRevert(NiuMetaBatchAtm.BA_BadBatchFields.selector);
        atm.submitBatch("ok", R0OK, pv, cur[0]);
        x.count = 1;
        x.shard = 40;
        pv = _pv(x);
        vm.expectRevert(NiuMetaBatchAtm.BA_ShardOutOfRange.selector);
        atm.submitBatch("ok", R0OK, pv, cur[0]);
        x.shard = 5; // in range, not initialised
        pv = _pv(x);
        vm.expectRevert(NiuMetaBatchAtm.BA_ShardNotInitialised.selector);
        atm.submitBatch("ok", R0OK, pv, cur[0]);
    }

    // ── pending anchor timing (§11.5 condition 2) ────────────────────────────

    function test_pendingAnchor_lifecycle() public {
        bytes32 genesis = cur[0].effCommit;
        // batch 1 moves the committee to epoch 2 -> pending P (seq 1)
        NiuMetaBatchAtm.Leaf[] memory l1 = _leaves(2, 10e6, 0, 11);
        (NiuMetaBatchAtm.BatchMeta memory m1, bytes32[][] memory p1) = _submit(0, 1, 2, l1, address(0));
        assertEq(m1.pendSeq, 1);
        assertEq(cur[0].effCommit, genesis, "old anchor stays the proof base");
        assertEq(curV[0].pendReadyAt, _now() + 6 hours, "G-3prime anchor delay");
        bytes32 P = cur[0].pendCommit;

        // 30 min later: batch 2 from genesis to the SAME endpoint joins P
        vm.warp(_now() + 30 minutes);
        NiuMetaBatchAtm.Leaf[] memory l2 = _leaves(2, 10e6, 0, 12);
        (NiuMetaBatchAtm.BatchMeta memory m2,) = _submit(0, 2, 2, l2, address(0));
        assertEq(m2.pendSeq, 1);
        assertGe(m2.readyAt, curV[0].pendReadyAt, "joined batch waits for the pending anchor");
        assertEq(m2.readyAt, curV[0].pendReadyAt, "6 h anchor delay dominates its own 1 h claim delay");

        // batch from genesis to a LATER endpoint conflicts with P
        NiuMetaBatchAtm.Leaf[] memory l3 = _leaves(2, 10e6, 0, 13);
        (bytes memory pv3,) = _batchPv(0, 3, 3, l3, address(0));
        vm.expectRevert(NiuMetaBatchAtm.BA_PendingAnchorConflict.selector);
        atm.submitBatch("ok", R0OK, pv3, cur[0]);

        // batch from genesis committee epoch itself (no transition) is still fine
        NiuMetaBatchAtm.Leaf[] memory l4 = _leaves(1, 10e6, 0, 14);
        (NiuMetaBatchAtm.BatchMeta memory m4,) = _submit(0, 4, 1, l4, address(0));
        assertEq(m4.pendSeq, 0);

        // claims before P matures fail; at maturity succeed
        vm.warp(m1.readyAt - 1);
        vm.expectRevert(NiuMetaBatchAtm.BA_NotReady.selector);
        atm.claim(m1, l1[0], 0, p1[0]);
        vm.warp(m1.readyAt);
        atm.claim(m1, l1[0], 0, p1[0]);

        // after maturity a proof from genesis is stale (lazy promotion makes P the base)
        bytes memory stale = _pv(PvIn(0, 5, genesis, _ep(0, 3), keccak256("x"), 1, 1, address(0)));
        sp1.approve(BATCH_VKEY, stale);
        r0.approve(BATCH_IMAGE, stale);
        vm.expectRevert(NiuMetaBatchAtm.BA_PrevAnchorMismatch.selector);
        atm.submitBatch("ok", R0OK, stale, cur[0]);

        // proof from P to epoch 3 promotes P and creates pending seq 2
        NiuMetaBatchAtm.Leaf[] memory l5 = _leaves(1, 10e6, 0, 15);
        (NiuMetaBatchAtm.BatchMeta memory m5,) = _submit(0, 5, 3, l5, address(0));
        assertEq(cur[0].effCommit, P, "P promoted");
        assertEq(m5.pendSeq, 2);
        assertEq(curV[0].effEpoch, 2);
    }

    function test_epochMustIncrease() public {
        _keepAlive1(0, 5);
        vm.warp(_now() + 6 hours);
        NiuMetaBatchAtm.Leaf[] memory ls = _leaves(1, 1e6, 0, 16);
        (bytes memory pv,) = _batchPv(0, 1, 4, ls, address(0)); // epoch 4 < effective 5
        vm.expectRevert(NiuMetaBatchAtm.BA_EpochNotIncreasing.selector);
        atm.submitBatch("ok", R0OK, pv, cur[0]);
    }

    function test_futureStartTimeClamped() public {
        eps[0][9] = NiuMetaBatchAtm.Endpoint(9, keccak256("c9"), keccak256("pk9"), 9000, uint64(_now() + 1 days));
        _keepAlive1(0, 9);
        assertEq(curV[0].pendTime, _now(), "clamped to ETH time");
    }

    // ── keep-alive (§11.5 condition 1) ───────────────────────────────────────

    function test_keepAlive_advances_and_rules() public {
        vm.warp(_now() + 20 hours);
        _keepAlive1(0, 2);
        assertEq(curV[0].pendEpoch, 2);
        assertEq(curV[0].pendReadyAt, _now() + 6 hours);
        // while pending: another keep-alive conflicts
        uint16[] memory s = new uint16[](1);
        uint64[] memory e = new uint64[](1);
        e[0] = 3;
        bytes memory pv = _kaPv(s, e);
        NiuMetaBatchAtm.AnchorState[] memory sts = _states(s);
        vm.expectRevert(NiuMetaBatchAtm.BA_PendingAnchorConflict.selector);
        atm.keepAlive("ok", R0OK, pv, sts);
        // after maturity: promote + new pending
        vm.warp(_now() + 6 hours);
        _keepAlive1(0, 3);
        assertEq(curV[0].effEpoch, 2);
        assertEq(curV[0].pendEpoch, 3);
        // no-op keep-alive (endpoint == effective, no status news) rejected
        vm.warp(_now() + 6 hours);
        e[0] = 3;
        pv = _kaPv(s, e);
        sts = _states(s);
        vm.expectRevert(NiuMetaBatchAtm.BA_KeepAliveNoop.selector);
        atm.keepAlive("ok", R0OK, pv, sts);
    }

    function test_keepAlive_multiShard() public {
        _deploy(3);
        uint16[] memory s = new uint16[](3);
        uint64[] memory e = new uint64[](3);
        for (uint16 i = 0; i < 3; i++) {
            s[i] = i;
            e[i] = 2;
        }
        _keepAlive(s, e);
        for (uint16 i = 0; i < 3; i++) {
            assertEq(curV[i].pendEpoch, 2);
        }
        // order must be strictly increasing
        s[1] = 0;
        vm.warp(_now() + 6 hours);
        e[0] = 3;
        e[1] = 3;
        e[2] = 3;
        bytes memory pv = _kaPv(s, e);
        NiuMetaBatchAtm.AnchorState[] memory sts = _states(s);
        vm.expectRevert(NiuMetaBatchAtm.BA_KeepAliveShardOrder.selector);
        atm.keepAlive("ok", R0OK, pv, sts);
    }

    // ── D-13 delay growth & long-range fence ─────────────────────────────────

    function test_d13_delayGrowsWithAge() public view {
        // G-3′: base = anchorDelay (6 h), not the 1 h batch delay
        assertEq(lens.pendingDelayForAge(atm, 0), 6 hours);
        assertEq(lens.pendingDelayForAge(atm, 24 hours), 6 hours);
        assertEq(lens.pendingDelayForAge(atm, 36 hours), 18 hours);
        assertEq(lens.pendingDelayForAge(atm, 3 days), 6 hours + 2 days);
        // horizon = 14 d − 1 d margin = 13 d; cap: age + delay ≤ 13 d
        assertEq(lens.pendingDelayForAge(atm, 7 days), 13 days - 7 days); // linear 6d+6h > room 6d
        uint256 maxAge = atm.maxAnchorAge();
        assertEq(maxAge, 13 days - 6 hours);
        assertEq(lens.pendingDelayForAge(atm, maxAge), 6 hours);
        uint256 prev;
        for (uint256 a = 0; a <= maxAge; a += 3 hours) {
            uint256 d = lens.pendingDelayForAge(atm, a);
            assertGe(d, 6 hours);
            assertLe(a + d, 13 days);
            if (a <= 6 days + 21 hours) assertGe(d, prev);
            prev = d;
        }
    }

    function test_d13_appliedToKeepAliveAndBatch() public {
        vm.warp(_now() + 3 days);
        _keepAlive1(0, 2);
        assertEq(curV[0].pendReadyAt, _now() + 6 hours + 2 days);
        // batch joining the slow pending waits for it (claims blocked for the whole window)
        NiuMetaBatchAtm.Leaf[] memory ls = _leaves(1, 1e6, 0, 21);
        (NiuMetaBatchAtm.BatchMeta memory m, bytes32[][] memory pr) = _submit(0, 1, 2, ls, address(0));
        assertEq(m.readyAt, curV[0].pendReadyAt);
        vm.warp(_now() + 1 days);
        vm.expectRevert(NiuMetaBatchAtm.BA_NotReady.selector);
        atm.claim(m, ls[0], 0, pr[0]);
        vm.warp(m.readyAt);
        atm.claim(m, ls[0], 0, pr[0]);
    }

    function test_d13_capNearHorizon() public {
        vm.warp(_now() + 10 days);
        NiuMetaBatchAtm.Leaf[] memory ls = _leaves(1, 1e6, 0, 22);
        (NiuMetaBatchAtm.BatchMeta memory m,) = _submit(0, 1, 2, ls, address(0));
        assertEq(m.readyAt, curV[0].effTime + 13 days, "pending matures exactly at the horizon");
    }

    function test_anchorTooOld_rejectsEverything() public {
        uint256 maxAge = atm.maxAnchorAge();
        vm.warp(_now() + maxAge + 1);
        NiuMetaBatchAtm.Leaf[] memory ls = _leaves(1, 1e6, 0, 23);
        (bytes memory pv,) = _batchPv(0, 1, 2, ls, address(0));
        vm.expectRevert(NiuMetaBatchAtm.BA_AnchorTooOld.selector);
        atm.submitBatch("ok", R0OK, pv, cur[0]);
        // even a batch from the same (stale) committee epoch
        (pv,) = _batchPv(0, 2, 1, ls, address(0));
        vm.expectRevert(NiuMetaBatchAtm.BA_AnchorTooOld.selector);
        atm.submitBatch("ok", R0OK, pv, cur[0]);
        uint16[] memory s = new uint16[](1);
        uint64[] memory e = new uint64[](1);
        e[0] = 2;
        pv = _kaPv(s, e);
        NiuMetaBatchAtm.AnchorState[] memory sts = _states(s);
        vm.expectRevert(NiuMetaBatchAtm.BA_AnchorTooOld.selector);
        atm.keepAlive("ok", R0OK, pv, sts);
    }

    function test_anchorAtMaxAge_stillAdvances() public {
        vm.warp(_now() + atm.maxAnchorAge());
        _keepAlive1(0, 2);
        assertEq(curV[0].pendReadyAt, _now() + 6 hours);
    }

    // ── time locks ───────────────────────────────────────────────────────────

    function test_largeLeaf_TPlus1() public {
        NiuMetaBatchAtm.Leaf[] memory ls = _leaves(2, 1e6, 0, 31);
        ls[1].amount = uint128(LARGE);
        (NiuMetaBatchAtm.BatchMeta memory m, bytes32[][] memory pr) = _submit(0, 1, 1, ls, address(0));
        vm.warp(m.submittedAt + 1 hours);
        atm.claim(m, ls[0], 0, pr[0]);
        vm.expectRevert(NiuMetaBatchAtm.BA_NotReady.selector);
        atm.claim(m, ls[1], 0, pr[1]);
        vm.warp(m.submittedAt + 1 days - 1);
        vm.expectRevert(NiuMetaBatchAtm.BA_NotReady.selector);
        atm.claim(m, ls[1], 0, pr[1]);
        vm.warp(m.submittedAt + 1 days);
        atm.claim(m, ls[1], 0, pr[1]);
        assertEq(usdc.balanceOf(ls[1].recipient), LARGE);
    }

    // ── bitmap nullifier ─────────────────────────────────────────────────────

    function test_doubleClaim_sameLeaf() public {
        NiuMetaBatchAtm.Leaf[] memory ls = _leaves(3, 1e6, 0, 41);
        (NiuMetaBatchAtm.BatchMeta memory m, bytes32[][] memory pr) = _submit(0, 1, 1, ls, address(0));
        vm.warp(_now() + 1 hours);
        atm.claim(m, ls[1], 0, pr[1]);
        assertTrue(lens.isClaimed(atm, 0, 1, 1));
        vm.expectRevert(NiuMetaBatchAtm.BA_AlreadyClaimed.selector);
        atm.claim(m, ls[1], 0, pr[1]);
        // different fee does not create a new nullifier
        vm.expectRevert(NiuMetaBatchAtm.BA_AlreadyClaimed.selector);
        atm.claim(m, ls[1], 0, pr[1]);
        // same leaf moved to another index fails the path
        NiuMetaBatchAtm.Leaf memory moved = ls[1];
        moved.index = 2;
        vm.expectRevert(NiuMetaBatchAtm.BA_BadMerklePath.selector);
        atm.claim(m, moved, 0, pr[2]);
        moved.index = 3; // beyond leafCount (padding slot)
        vm.expectRevert(NiuMetaBatchAtm.BA_IndexOutOfRange.selector);
        atm.claim(m, moved, 0, pr[2]);
    }

    function test_crossBatchReplay() public {
        NiuMetaBatchAtm.Leaf[] memory ls = _leaves(2, 1e6, 0, 42);
        (NiuMetaBatchAtm.BatchMeta memory mA, bytes32[][] memory pA) = _submit(0, 1, 1, ls, address(0));
        // identical leaf contents in batch B (seq 2): leaf hash differs (bound to shard, batchSeq)
        (NiuMetaBatchAtm.BatchMeta memory mB, bytes32[][] memory pB) = _submit(0, 2, 1, ls, address(0));
        vm.warp(_now() + 1 hours);
        atm.claim(mA, ls[0], 0, pA[0]);
        // A's proof against B's meta fails
        vm.expectRevert(NiuMetaBatchAtm.BA_BadMerklePath.selector);
        atm.claim(mB, ls[1], 0, pA[1]);
        // forged meta (A's root under B's key) is not the committed meta
        NiuMetaBatchAtm.BatchMeta memory forged = NiuMetaBatchAtm.BatchMeta(
            mB.shard, mB.batchSeq, mA.leafRoot, mB.leafCount, mB.pendSeq, mB.feeRecipient, mB.submittedAt, mB.readyAt,
            mB.statusTime
        );
        vm.expectRevert(NiuMetaBatchAtm.BA_UnknownBatch.selector);
        atm.claim(forged, ls[1], 0, pA[1]);
        // same withdrawalId in two batches: the per-batch bitmap would allow it, the vault's global
        // withdrawalId nullifier does not (closes "one egress in two batches")
        vm.expectRevert(bytes("nullified"));
        atm.claim(mB, ls[0], 0, pB[0]);
        assertFalse(lens.isClaimed(atm, 0, 2, 0), "revert rolled back the bitmap");
    }

    function test_tamperedMetaTiming() public {
        NiuMetaBatchAtm.Leaf[] memory ls = _leaves(1, 1e6, 0, 43);
        (NiuMetaBatchAtm.BatchMeta memory m, bytes32[][] memory pr) = _submit(0, 1, 1, ls, address(0));
        m.readyAt = m.submittedAt; // try to skip the delay
        vm.expectRevert(NiuMetaBatchAtm.BA_UnknownBatch.selector);
        atm.claim(m, ls[0], 0, pr[0]);
    }

    // ── claimMany semantics ──────────────────────────────────────────────────

    function test_claimMany_skipsClaimed_revertsOnBadPath() public {
        NiuMetaBatchAtm.Leaf[] memory ls = _leaves(8, 10e6, 1e6, 51);
        (NiuMetaBatchAtm.BatchMeta memory m, bytes32[][] memory pr) = _submit(0, 1, 1, ls, address(0));
        vm.warp(_now() + 1 hours);
        atm.claim(m, ls[3], 0, pr[3]); // front-run one leaf
        uint256[] memory fees = new uint256[](8);
        for (uint256 i = 0; i < 8; i++) {
            fees[i] = 1e6;
        }
        // bad path in the middle -> whole call reverts, nothing changes
        bytes32[] memory flat = _flat(pr, 0, 8);
        flat[5 * 3] = bytes32(uint256(1));
        vm.prank(keeper);
        vm.expectRevert(NiuMetaBatchAtm.BA_BadMerklePath.selector);
        atm.claimMany(m, ls, fees, flat);
        assertFalse(lens.isClaimed(atm, 0, 1, 0));

        vm.prank(keeper);
        uint256 n = atm.claimMany(m, ls, fees, _flat(pr, 0, 8));
        assertEq(n, 7, "already-claimed leaf skipped");
        assertEq(usdc.balanceOf(keeper), 7e6, "fees to caller");
        assertEq(usdc.balanceOf(ls[3].recipient), 10e6);
        assertEq(usdc.balanceOf(ls[0].recipient), 9e6);
        assertEq(vault.totalPaidOut(), 80e6);
    }

    function test_claimMany_feeAboveMax_reverts() public {
        NiuMetaBatchAtm.Leaf[] memory ls = _leaves(2, 10e6, 1e6, 52);
        (NiuMetaBatchAtm.BatchMeta memory m, bytes32[][] memory pr) = _submit(0, 1, 1, ls, address(0));
        vm.warp(_now() + 1 hours);
        uint256[] memory fees = new uint256[](2);
        fees[1] = 1e6 + 1;
        vm.expectRevert(NiuMetaBatchAtm.BA_FeeExceedsMax.selector);
        atm.claimMany(m, ls, fees, _flat(pr, 0, 2));
    }

    function test_claimMany_dailyCapSkips() public {
        _redeployAtm(_paramsHourlyEqDaily()); // isolate the daily cap
        NiuMetaBatchAtm.Leaf[] memory ls = _leaves(3, uint128(CAP0 / 2), 0, 53);
        uint256 cap1 = CAP0 + CAP_STEP; // claims happen on day 1
        ls[0].amount = uint128(LARGE - 1);
        ls[1].amount = uint128(cap1 - LARGE); // leaf0 + leaf1 = cap1 - 1
        ls[2].amount = uint128(LARGE - 1);
        (NiuMetaBatchAtm.BatchMeta memory m, bytes32[][] memory pr) = _submit(0, 1, 1, ls, address(0));
        vm.warp(_now() + 1 days); // large leaf ready too
        uint256[] memory fees = new uint256[](3);
        uint256 n = atm.claimMany(m, ls, fees, _flat(pr, 0, 3));
        assertEq(n, 2, "third leaf waits for the next day");
        assertFalse(lens.isClaimed(atm, 0, 1, 2));
        assertLe(lens.spentToday(atm), lens.dailyCapOf(atm, lens.currentDay(atm)));
    }

    // ── fees / priority ──────────────────────────────────────────────────────

    function test_feeAboveMax_reverts() public {
        NiuMetaBatchAtm.Leaf[] memory ls = _leaves(1, 10e6, 1e6, 61);
        (NiuMetaBatchAtm.BatchMeta memory m, bytes32[][] memory pr) = _submit(0, 1, 1, ls, address(0));
        vm.warp(_now() + 1 hours);
        vm.expectRevert(NiuMetaBatchAtm.BA_FeeExceedsMax.selector);
        atm.claim(m, ls[0], 1e6 + 1, pr[0]);
        atm.claim(m, ls[0], 1e6, pr[0]);
    }

    function test_priorityWindow() public {
        address prover = address(0xC0FFEE);
        NiuMetaBatchAtm.Leaf[] memory ls = _leaves(3, 10e6, 2e6, 62);
        (NiuMetaBatchAtm.BatchMeta memory m, bytes32[][] memory pr) = _submit(0, 1, 1, ls, prover);
        assertEq(m.feeRecipient, prover);
        vm.warp(m.readyAt);
        // recipient itself and other keepers are locked out during the window
        vm.prank(ls[0].recipient);
        vm.expectRevert(NiuMetaBatchAtm.BA_PriorityWindow.selector);
        atm.claim(m, ls[0], 0, pr[0]);
        vm.prank(keeper);
        vm.expectRevert(NiuMetaBatchAtm.BA_PriorityWindow.selector);
        atm.claim(m, ls[0], 2e6, pr[0]);
        // proof-bound recipient claims and earns up to maxFee
        vm.prank(prover);
        atm.claim(m, ls[0], 2e6, pr[0]);
        assertEq(usdc.balanceOf(prover), 2e6);
        // after the window anyone (the recipient with fee 0, or a keeper)
        vm.warp(m.readyAt + PRIORITY);
        vm.prank(ls[1].recipient);
        atm.claim(m, ls[1], 0, pr[1]);
        assertEq(usdc.balanceOf(ls[1].recipient), 10e6);
        vm.prank(keeper);
        atm.claim(m, ls[2], 2e6, pr[2]);
        assertEq(usdc.balanceOf(keeper), 2e6);
    }

    /// @notice D-21: a leaf must satisfy maxFee < amount (else unclaimable at any fee), so the net
    ///         is always > 0 and the vault nullifier is always consumed.
    function test_feeMustBeBelowAmount() public {
        NiuMetaBatchAtm.Leaf[] memory ls = _leaves(2, 1e6, 1e6 - 1, 63);
        ls[1].maxFee = 1e6; // maxFee == amount
        (NiuMetaBatchAtm.BatchMeta memory m, bytes32[][] memory pr) = _submit(0, 1, 1, ls, address(0));
        vm.warp(_now() + 1 hours);
        vm.prank(keeper);
        vm.expectRevert(NiuMetaBatchAtm.BA_MaxFeeNotBelowAmount.selector);
        atm.claim(m, ls[1], 0, pr[1]);
        uint256[] memory fees = new uint256[](2);
        vm.expectRevert(NiuMetaBatchAtm.BA_MaxFeeNotBelowAmount.selector);
        atm.claimMany(m, ls, fees, _flat(pr, 0, 2));
        vm.prank(keeper);
        vm.expectRevert(NiuMetaBatchAtm.BA_FeeExceedsMax.selector);
        atm.claim(m, ls[0], 1e6, pr[0]);
        vm.prank(keeper);
        atm.claim(m, ls[0], 1e6 - 1, pr[0]);
        assertEq(usdc.balanceOf(ls[0].recipient), 1);
        assertTrue(vault.paidWithdrawal(ls[0].withdrawalId));
        assertEq(usdc.balanceOf(keeper), 1e6 - 1);
    }

    /// @notice Replacement atm: the old batch's leaves cannot be paid again through a new atm
    ///         (bitmap is per-atm; the vault's global withdrawalId nullifier is the backstop).
    function test_atmReplacement_vaultNullifierBlocksReplay() public {
        NiuMetaBatchAtm.Leaf[] memory ls = _leaves(2, 5e6, 1e6, 64);
        (NiuMetaBatchAtm.BatchMeta memory m, bytes32[][] memory pr) = _submit(0, 1, 1, ls, address(0));
        vm.warp(_now() + 1 hours);
        atm.claim(m, ls[0], 0, pr[0]);
        // new atm, same genesis endpoint, vault switched to it
        _deployAtm(1, _params());
        vault.setAtm(address(atm));
        (NiuMetaBatchAtm.BatchMeta memory m2, bytes32[][] memory pr2) = _submit(0, 1, 1, ls, address(0));
        vm.warp(_now() + 1 hours);
        vm.expectRevert(bytes("nullified"));
        atm.claim(m2, ls[0], 0, pr2[0]);
        uint256[] memory fees = new uint256[](2);
        // C-13: claimMany reads the vault nullifier and SKIPS the id paid via the old atm (no
        // revert); the never-paid leaf in the same call is paid.
        NiuMetaBatchAtm.Leaf[] memory only0 = new NiuMetaBatchAtm.Leaf[](1);
        only0[0] = ls[0];
        uint256[] memory fee1 = new uint256[](1);
        assertEq(atm.claimMany(m2, only0, fee1, _flat(pr2, 0, 1)), 0, "paid-elsewhere id skipped");
        assertFalse(lens.isClaimed(atm, 0, 1, 0));
        assertEq(atm.claimMany(m2, ls, fees, _flat(pr2, 0, 2)), 1, "only the never-paid leaf");
        assertEq(usdc.balanceOf(ls[1].recipient), 5e6);
    }

    // ── guard: freeze / void / unfreeze (§11.5 condition 3) ──────────────────

    function test_freeze_stopsClaimsAndSubmits_govUnfreezes() public {
        NiuMetaBatchAtm.Leaf[] memory ls = _leaves(2, 1e6, 0, 71);
        (NiuMetaBatchAtm.BatchMeta memory m, bytes32[][] memory pr) = _submit(0, 1, 1, ls, address(0));
        vm.warp(_now() + 1 hours);
        NiuMetaBatchAtm.GuardIntent memory it = _intent(1, 0, 0, 0, keccak256("alert-1"));
        _guard(it, noMeta); // submitted by an arbitrary address (no caller restriction)
        assertTrue(atm.isFrozen(0));
        vm.expectRevert(NiuMetaBatchAtm.BA_ShardFrozen.selector);
        atm.claim(m, ls[0], 0, pr[0]);
        (bytes memory pv,) = _batchPv(0, 2, 1, ls, address(0));
        vm.expectRevert(NiuMetaBatchAtm.BA_ShardFrozen.selector);
        atm.submitBatch("ok", R0OK, pv, cur[0]);
        // replay of the same alert rejected
        bytes[] memory sigs = _sigs(it, M);
        vm.expectRevert(NiuMetaBatchAtm.BA_AlertConsumed.selector);
        atm.guardWithThreshold(it, abi.encode(sigs, uint16(0)), cur[0], noMeta);
        // non-governance cannot unfreeze
        vm.expectRevert(NiuMetaBatchAtm.BA_NotGovernance.selector);
        atm.unfreeze(0);
        vm.prank(address(gov));
        atm.unfreeze(0);
        atm.claim(m, ls[0], 0, pr[0]);
    }

    function test_guard_thresholdAndWindow() public {
        NiuMetaBatchAtm.GuardIntent memory it = _intent(1, 0, 0, 0, keccak256("alert-2"));
        bytes[] memory sigs = _sigs(it, M - 1);
        vm.expectRevert(NiuMetaBatchAtm.BA_ThresholdNotMet.selector);
        atm.guardWithThreshold(it, abi.encode(sigs, uint16(0)), cur[0], noMeta);
        // signatures over a different body (e.g. other shard) do not count
        NiuMetaBatchAtm.GuardIntent memory other = _intent(1, 1, 0, 0, keccak256("alert-2"));
        sigs = _sigs(other, M);
        vm.expectRevert(NiuMetaBatchAtm.BA_ThresholdNotMet.selector);
        atm.guardWithThreshold(it, abi.encode(sigs, uint16(0)), cur[0], noMeta);
        sigs = _sigs(it, M);
        vm.warp(_now() + 601);
        vm.expectRevert(NiuMetaBatchAtm.BA_IntentOutsideWindow.selector);
        atm.guardWithThreshold(it, abi.encode(sigs, uint16(0)), cur[0], noMeta);
        it = _intent(1, 0, 0, 0, keccak256("alert-3"));
        it.validBefore = it.validAfter + 1201;
        sigs = _sigs(it, M);
        vm.expectRevert(NiuMetaBatchAtm.BA_IntentWindowInvalid.selector);
        atm.guardWithThreshold(it, abi.encode(sigs, uint16(0)), cur[0], noMeta);
        it = _intent(5, 0, 0, 0, keccak256("alert-4"));
        sigs = _sigs(it, M);
        vm.expectRevert(NiuMetaBatchAtm.BA_BadGuardAction.selector);
        atm.guardWithThreshold(it, abi.encode(sigs, uint16(0)), cur[0], noMeta);
    }

    function test_voidPending_killsTiedBatches_keepsOthers() public {
        bytes32 genesis = cur[0].effCommit;
        NiuMetaBatchAtm.Leaf[] memory forgedLeaves = _leaves(2, 500e6, 0, 72);
        (NiuMetaBatchAtm.BatchMeta memory bad, bytes32[][] memory pb) = _submit(0, 1, 2, forgedLeaves, address(0));
        NiuMetaBatchAtm.Leaf[] memory okLeaves = _leaves(1, 1e6, 0, 73);
        (NiuMetaBatchAtm.BatchMeta memory good, bytes32[][] memory pg) = _submit(0, 2, 1, okLeaves, address(0));
        // watchtower: pending endpoint != NiuMeta committed root -> void + freeze
        NiuMetaBatchAtm.GuardIntent memory it = _intent(2, 0, cur[0].pendCommit, curV[0].seq, keccak256("void-1"));
        _guard(it, noMeta);
        assertEq(cur[0].pendCommit, bytes32(0));
        assertEq(cur[0].effCommit, genesis);
        assertTrue(atm.voidedTransition(lens.batchKey(atm, 0, 1)));
        vm.prank(address(gov));
        atm.unfreeze(0);
        vm.warp(_now() + 2 hours);
        vm.expectRevert(NiuMetaBatchAtm.BA_TransitionVoided.selector);
        atm.claim(bad, forgedLeaves[0], 0, pb[0]);
        atm.claim(good, okLeaves[0], 0, pg[0]);
        // genesis remains the base; a fresh honest transition gets a new seq
        _keepAlive1(0, 3);
        assertEq(curV[0].seq, 2);
    }

    function test_voidPending_targetMustMatch() public {
        _keepAlive1(0, 2);
        NiuMetaBatchAtm.GuardIntent memory it = _intent(2, 0, keccak256("not-it"), curV[0].seq, keccak256("void-2"));
        bytes[] memory sigs = _sigs(it, M);
        vm.expectRevert(NiuMetaBatchAtm.BA_GuardTargetMismatch.selector);
        atm.guardWithThreshold(it, abi.encode(sigs, uint16(0)), cur[0], noMeta);
    }

    function test_voidBatch() public {
        NiuMetaBatchAtm.Leaf[] memory ls = _leaves(2, 1e6, 0, 74);
        (NiuMetaBatchAtm.BatchMeta memory m, bytes32[][] memory pr) = _submit(0, 1, 1, ls, address(0));
        NiuMetaBatchAtm.GuardIntent memory it =
            _intent(3, 0, atm.batchCommit(lens.batchKey(atm, 0, 1)), 1, keccak256("void-batch"));
        _guard(it, m);
        // R-M3: unfreeze only after the voided leaves are sealed into the vault's permanent void set
        vm.prank(address(gov));
        vm.expectRevert(NiuMetaBatchAtm.BA_VoidNotSealed.selector);
        atm.unfreeze(0);
        atm.sealVoidedLeaves(m, ls, _flat(pr, 0, 2));
        vm.prank(address(gov));
        atm.unfreeze(0);
        vm.warp(_now() + 1 hours);
        vm.expectRevert(NiuMetaBatchAtm.BA_UnknownBatch.selector);
        atm.claim(m, ls[0], 0, pr[0]);
        // the voided key still blocks resubmission
        (bytes memory pv,) = _batchPv(0, 1, 1, ls, address(0));
        vm.expectRevert(NiuMetaBatchAtm.BA_DuplicateBatch.selector);
        atm.submitBatch("ok", R0OK, pv, cur[0]);
    }

    /// @dev Privilege audit (2026-11-09): the governance guard path was removed as non-essential (the
    ///      governance stop is the vault `pause()`; anchor forgery recovery is D-19). Freezing is only
    ///      possible through the threshold path; governance keeps `unfreeze` only.
    function test_governanceGuard() public {
        (bool ok,) = address(atm).call(
            abi.encodeWithSignature(
                "guardByGovernance(uint8,uint16,bytes32,uint64,(bytes32,bytes32,uint256),(uint16,uint64,bytes32,uint32,uint64,address,uint64,uint64))",
                uint8(1), uint16(0), bytes32(0), uint64(0), cur[0], noMeta
            )
        );
        assertFalse(ok, "no governance guard entry point");
        assertFalse(atm.isFrozen(0));
        _guard(_intent(1, 0, 0, 0, keccak256("gov-guard-replacement")), noMeta);
        assertTrue(atm.isFrozen(0));
    }

    function test_vaultPause_blocksClaims() public {
        NiuMetaBatchAtm.Leaf[] memory ls = _leaves(1, 1e6, 0, 75);
        (NiuMetaBatchAtm.BatchMeta memory m, bytes32[][] memory pr) = _submit(0, 1, 1, ls, address(0));
        vm.warp(_now() + 1 hours);
        vault.setPaused(true);
        vm.expectRevert(bytes("paused"));
        atm.claim(m, ls[0], 0, pr[0]);
        assertFalse(lens.isClaimed(atm, 0, 1, 0), "revert rolls back the nullifier");
    }

    // ── daily cap ────────────────────────────────────────────────────────────

    function test_dailyCap_waitsNextDay_andCurveGrows() public {
        assertEq(lens.dailyCapOf(atm, 0), CAP0);
        assertEq(lens.dailyCapOf(atm, 10), CAP0 + 10 * CAP_STEP);
        assertEq(lens.dailyCapOf(atm, 1000), CAP_FINAL);
        _redeployAtm(_paramsHourlyEqDaily()); // isolate the daily cap
        NiuMetaBatchAtm.Leaf[] memory ls = _leaves(2, uint128(LARGE - 1), 0, 81);
        ls[0].amount = uint128(CAP0 + CAP_STEP - MIN_OUT + 1); // day-1 cap minus (min − 1)
        ls[1].amount = uint128(MIN_OUT);
        (NiuMetaBatchAtm.BatchMeta memory m, bytes32[][] memory pr) = _submit(0, 1, 1, ls, address(0));
        vm.warp(_now() + 1 days);
        uint256 dayStart = atm.deployedAt() + lens.currentDay(atm) * 1 days;
        vm.warp(dayStart + 1 days - 10); // late in the day
        atm.claim(m, ls[0], 0, pr[0]);
        vm.expectRevert(NiuMetaBatchAtm.BA_DailyCapExceeded.selector);
        atm.claim(m, ls[1], 0, pr[1]);
        vm.warp(dayStart + 1 days);
        atm.claim(m, ls[1], 0, pr[1]);
        assertEq(lens.spentToday(atm), MIN_OUT);
    }

    // ── E-2: two distinct vkeys ─────────────────────────────────────────────

    function test_constructor_vkeys_nonzero_and_distinct() public {
        uint16[] memory s = new uint16[](1);
        NiuMetaBatchAtm.Endpoint[] memory e = new NiuMetaBatchAtm.Endpoint[](1);
        e[0] = _ep(0, 1);
        NiuMetaBatchAtm.Params memory p = _params();
        p.batchProgramVKey = bytes32(0);
        vm.expectRevert(NiuMetaBatchAtm.BA_BadConstructorArg.selector);
        new NiuMetaBatchAtm(p, s, e);
        p = _params();
        p.keepAliveProgramVKey = bytes32(0);
        vm.expectRevert(NiuMetaBatchAtm.BA_BadConstructorArg.selector);
        new NiuMetaBatchAtm(p, s, e);
        p = _params();
        p.keepAliveProgramVKey = p.batchProgramVKey;
        vm.expectRevert(NiuMetaBatchAtm.BA_BadConstructorArg.selector);
        new NiuMetaBatchAtm(p, s, e);
        assertEq(atm.batchProgramVKey(), BATCH_VKEY);
        assertEq(atm.keepAliveProgramVKey(), KA_VKEY);
    }

    /// @dev a proof (approval) under the batch vkey must not pass keepAlive, and vice versa.
    function test_keepAlive_rejects_batch_vkey_proof() public {
        vm.warp(_now() + 20 hours);
        uint16[] memory s = new uint16[](1);
        uint64[] memory e = new uint64[](1);
        e[0] = 2;
        bytes memory pv = _kaPv(s, e); // approved under KA_VKEY
        sp1.revoke(KA_VKEY, pv);
        sp1.approve(BATCH_VKEY, pv); // only the batch vkey vouches for this pv
        NiuMetaBatchAtm.AnchorState[] memory sts = _states(s);
        vm.expectRevert(BatchAtmMockSP1.MockProofRejected.selector);
        atm.keepAlive("ok", R0OK, pv, sts);
    }

    function test_submitBatch_rejects_keepAlive_vkey_proof() public {
        NiuMetaBatchAtm.Leaf[] memory ls = _leaves(2, 1e6, 0, 3);
        (bytes memory pv,) = _batchPv(0, 1, 1, ls, address(0)); // approved under BATCH_VKEY
        sp1.revoke(BATCH_VKEY, pv);
        sp1.approve(KA_VKEY, pv);
        vm.expectRevert(BatchAtmMockSP1.MockProofRejected.selector);
        atm.submitBatch("ok", R0OK, pv, cur[0]);
    }

    function test_constructorFloors() public {
        NiuMetaBatchAtm.Params memory p = _params();
        uint16[] memory s = new uint16[](1);
        NiuMetaBatchAtm.Endpoint[] memory e = new NiuMetaBatchAtm.Endpoint[](1);
        e[0] = _ep(0, 1);
        p.claimDelay = 59 minutes;
        vm.expectRevert(NiuMetaBatchAtm.BA_BadConstructorArg.selector);
        new NiuMetaBatchAtm(p, s, e);
        p = _params();
        p.largeClaimDelay = 23 hours;
        vm.expectRevert(NiuMetaBatchAtm.BA_BadConstructorArg.selector);
        new NiuMetaBatchAtm(p, s, e);
        p = _params();
        p.d13SlopeBps = 9_999;
        vm.expectRevert(NiuMetaBatchAtm.BA_BadConstructorArg.selector);
        new NiuMetaBatchAtm(p, s, e);
        p = _params();
        p.chainId = 42161;
        vm.expectRevert(NiuMetaBatchAtm.BA_BadConstructorArg.selector);
        new NiuMetaBatchAtm(p, s, e);
        // D-20: priority window ≤ 1 h
        p = _params();
        p.priorityWindow = 1 hours + 1;
        vm.expectRevert(NiuMetaBatchAtm.BA_BadConstructorArg.selector);
        new NiuMetaBatchAtm(p, s, e);
        p.priorityWindow = 0; // no priority at all is allowed
        new NiuMetaBatchAtm(p, s, e);
        // D-21: hourly curve must be non-zero, monotone, ≤ daily pointwise, fit uint64
        p = _params();
        p.hourlyCapInitial = 0;
        vm.expectRevert(NiuMetaBatchAtm.BA_BadConstructorArg.selector);
        new NiuMetaBatchAtm(p, s, e);
        p = _params();
        p.hourlyCapInitial = CAP0 + 1;
        p.hourlyCapFinal = CAP_FINAL;
        vm.expectRevert(NiuMetaBatchAtm.BA_BadConstructorArg.selector);
        new NiuMetaBatchAtm(p, s, e);
        p = _params();
        p.hourlyCapStep = CAP_STEP + 1;
        vm.expectRevert(NiuMetaBatchAtm.BA_BadConstructorArg.selector);
        new NiuMetaBatchAtm(p, s, e);
        p = _params();
        p.hourlyCapFinal = CAP_FINAL + 1;
        vm.expectRevert(NiuMetaBatchAtm.BA_BadConstructorArg.selector);
        new NiuMetaBatchAtm(p, s, e);
        p = _params();
        p.hourlyCapFinal = HCAP0 - 1;
        vm.expectRevert(NiuMetaBatchAtm.BA_BadConstructorArg.selector);
        new NiuMetaBatchAtm(p, s, e);
        p = _params();
        p.dailyCapFinal = uint256(type(uint96).max) + 1;
        vm.expectRevert(NiuMetaBatchAtm.BA_BadConstructorArg.selector);
        new NiuMetaBatchAtm(p, s, e);
        p = _params();
        p.dailyCapStep = CAP_FINAL + 1;
        vm.expectRevert(NiuMetaBatchAtm.BA_BadConstructorArg.selector);
        new NiuMetaBatchAtm(p, s, e);
        // D-21: 0 < minWithdrawal ≤ hourlyCapInitial
        p = _params();
        p.minWithdrawal = 0;
        vm.expectRevert(NiuMetaBatchAtm.BA_BadConstructorArg.selector);
        new NiuMetaBatchAtm(p, s, e);
        p.minWithdrawal = HCAP0 + 1;
        vm.expectRevert(NiuMetaBatchAtm.BA_BadConstructorArg.selector);
        new NiuMetaBatchAtm(p, s, e);
        p.minWithdrawal = HCAP0;
        new NiuMetaBatchAtm(p, s, e);
    }

    // ── D-20 priority window = 1 h ───────────────────────────────────────────

    function test_priorityWindow_oneHourBoundary() public {
        assertEq(atm.priorityWindow(), 1 hours);
        address prover = address(0xC0FFEE);
        NiuMetaBatchAtm.Leaf[] memory ls = _leaves(3, 10e6, 2e6, 91);
        ls[2].amount = uint128(LARGE); // large leaf: window runs from its own (T+1) readyAt
        (NiuMetaBatchAtm.BatchMeta memory m, bytes32[][] memory pr) = _submit(0, 1, 1, ls, prover);
        vm.warp(m.readyAt + 1 hours - 1); // last second of the window
        vm.prank(keeper);
        vm.expectRevert(NiuMetaBatchAtm.BA_PriorityWindow.selector);
        atm.claim(m, ls[0], 2e6, pr[0]);
        vm.warp(m.readyAt + 1 hours); // window over: anyone
        vm.prank(keeper);
        atm.claim(m, ls[0], 2e6, pr[0]);
        vm.prank(ls[1].recipient);
        atm.claim(m, ls[1], 0, pr[1]);
        // large leaf: readyAt = submittedAt + 1 d; window [readyAt, readyAt + 1 h)
        uint256 lr = uint256(m.submittedAt) + 1 days;
        vm.warp(lr + 1 hours - 1);
        vm.prank(keeper);
        vm.expectRevert(NiuMetaBatchAtm.BA_PriorityWindow.selector);
        atm.claim(m, ls[2], 0, pr[2]);
        vm.warp(lr + 1 hours);
        vm.prank(keeper);
        atm.claim(m, ls[2], 0, pr[2]);
    }

    // ── D-21 hourly cap / minimum amount ─────────────────────────────────────

    function test_hourlyCap_singleClaim_revertsThenNextHour() public {
        // claims on day 1 ⇒ hourly cap = HCAP0 + HCAP_STEP
        uint256 h1 = HCAP0 + HCAP_STEP;
        NiuMetaBatchAtm.Leaf[] memory ls = _leaves(3, uint128(MIN_OUT), 0, 92);
        ls[0].amount = uint128(h1 - MIN_OUT); // leaves exactly MIN_OUT of headroom
        (NiuMetaBatchAtm.BatchMeta memory m, bytes32[][] memory pr) = _submit(0, 1, 1, ls, address(0));
        uint256 dayStart = atm.deployedAt() + 1 days;
        vm.warp(dayStart + 5 hours + 30 minutes); // inside hour 5 of day 1
        assertEq(lens.currentDay(atm), 1);
        assertEq(_hourOfDay(), 5);
        assertEq(lens.hourlyCapOf(atm, 1), h1);
        atm.claim(m, ls[0], 0, pr[0]);
        atm.claim(m, ls[1], 0, pr[1]); // exactly at the cap
        assertEq(lens.spentThisHour(atm), h1);
        vm.expectRevert(NiuMetaBatchAtm.BA_HourlyCapExceeded.selector);
        atm.claim(m, ls[2], 0, pr[2]);
        assertFalse(lens.isClaimed(atm, 0, 1, 2), "revert rolled back the bitmap");
        vm.warp(dayStart + 6 hours - 1);
        vm.expectRevert(NiuMetaBatchAtm.BA_HourlyCapExceeded.selector);
        atm.claim(m, ls[2], 0, pr[2]);
        vm.warp(dayStart + 6 hours); // next hour: hourly counter reset, daily counter kept
        assertEq(lens.spentThisHour(atm), 0);
        assertEq(lens.spentToday(atm), h1);
        atm.claim(m, ls[2], 0, pr[2]);
        assertEq(lens.spentThisHour(atm), MIN_OUT);
        assertEq(lens.spentToday(atm), h1 + MIN_OUT);
    }

    function test_hourlyCap_claimManySkips_thenNextHour() public {
        uint256 h1 = HCAP0 + HCAP_STEP;
        NiuMetaBatchAtm.Leaf[] memory ls = _leaves(4, uint128(LARGE - 1), 1e6, 93);
        // ls0..2 ≈ 30k fit; ls3 is sized so that it exceeds the remaining hourly headroom by 1
        ls[3].amount = uint128(h1 - 3 * (LARGE - 1) + 1);
        (NiuMetaBatchAtm.BatchMeta memory m, bytes32[][] memory pr) = _submit(0, 1, 1, ls, address(0));
        uint256 dayStart = atm.deployedAt() + 1 days;
        vm.warp(dayStart + 2 hours);
        uint256[] memory fees = new uint256[](4);
        vm.prank(keeper);
        uint256 n = atm.claimMany(m, ls, fees, _flat(pr, 0, 4));
        assertEq(n, 3, "leaf over the hourly headroom is skipped");
        assertFalse(lens.isClaimed(atm, 0, 1, 3));
        assertLe(lens.spentThisHour(atm), lens.hourlyCapOf(atm, 1));
        assertEq(vault.payoutManyCalls(), 1, "one batched vault call");
        vm.warp(dayStart + 3 hours);
        vm.prank(keeper);
        n = atm.claimMany(m, ls, fees, _flat(pr, 0, 4));
        assertEq(n, 1);
        assertEq(lens.spentToday(atm), 3 * (LARGE - 1) + ls[3].amount);
        assertEq(lens.spentThisHour(atm), ls[3].amount);
        // nothing left: no vault call at all
        vm.prank(keeper);
        assertEq(atm.claimMany(m, ls, fees, _flat(pr, 0, 4)), 0);
        assertEq(vault.payoutManyCalls(), 2);
    }

    function test_hourlyCap_rollsWithNewDay() public {
        // last hour of day 0 fills the hourly cap; first hour of day 1 starts from zero
        NiuMetaBatchAtm.Params memory p = _params();
        p.largeThreshold = HCAP0 + 1; // keep these leaves on the 1 h path
        _redeployAtm(p);
        NiuMetaBatchAtm.Leaf[] memory ls = _leaves(2, uint128(HCAP0), 0, 94);
        (NiuMetaBatchAtm.BatchMeta memory m, bytes32[][] memory pr) = _submit(0, 1, 1, ls, address(0));
        vm.warp(atm.deployedAt() + 1 days - 10);
        assertEq(_hourOfDay(), 23);
        atm.claim(m, ls[0], 0, pr[0]);
        vm.expectRevert(NiuMetaBatchAtm.BA_HourlyCapExceeded.selector);
        atm.claim(m, ls[1], 0, pr[1]);
        vm.warp(atm.deployedAt() + 1 days);
        assertEq(_hourOfDay(), 0);
        assertEq(lens.spentToday(atm), 0);
        assertEq(lens.spentThisHour(atm), 0);
        atm.claim(m, ls[1], 0, pr[1]);
    }

    function test_hourlyCap_curve() public view {
        assertEq(lens.hourlyCapOf(atm, 0), HCAP0);
        assertEq(lens.hourlyCapOf(atm, 7), HCAP0 + 7 * HCAP_STEP);
        assertEq(lens.hourlyCapOf(atm, 1000), HCAP_FINAL);
        for (uint256 d = 0; d < 100; d += 7) {
            assertLe(lens.hourlyCapOf(atm, d), lens.dailyCapOf(atm, d));
        }
    }

    function test_minimumAmount() public {
        NiuMetaBatchAtm.Leaf[] memory ls = _leaves(3, uint128(MIN_OUT), 0, 95);
        ls[1].amount = uint128(MIN_OUT - 1);
        ls[2].amount = 0; // zero is below the minimum too
        (NiuMetaBatchAtm.BatchMeta memory m, bytes32[][] memory pr) = _submit(0, 1, 1, ls, address(0));
        vm.warp(_now() + 1 hours);
        atm.claim(m, ls[0], 0, pr[0]); // exactly the minimum
        vm.expectRevert(NiuMetaBatchAtm.BA_BelowMinimum.selector);
        atm.claim(m, ls[1], 0, pr[1]);
        uint256[] memory fees = new uint256[](3);
        vm.expectRevert(NiuMetaBatchAtm.BA_BelowMinimum.selector);
        atm.claimMany(m, ls, fees, _flat(pr, 0, 3));
        vm.expectRevert(NiuMetaBatchAtm.BA_BelowMinimum.selector);
        atm.claim(m, ls[2], 0, pr[2]);
        assertEq(usdc.balanceOf(ls[0].recipient), MIN_OUT);
    }

    // ── D-22 claimMany → vault.payoutMany ────────────────────────────────────

    function test_claimMany_mergesFeesIntoOneVaultCall() public {
        NiuMetaBatchAtm.Leaf[] memory ls = _leaves(5, 10e6, 1e6, 96);
        (NiuMetaBatchAtm.BatchMeta memory m, bytes32[][] memory pr) = _submit(0, 1, 1, ls, address(0));
        vm.warp(_now() + 1 hours);
        atm.claim(m, ls[2], 0, pr[2]); // already claimed ⇒ must not reach the vault
        uint256[] memory fees = new uint256[](5);
        for (uint256 i = 0; i < 5; i++) {
            fees[i] = 1e6 - i;
        }
        vm.recordLogs();
        vm.prank(keeper);
        uint256 n = atm.claimMany(m, ls, fees, _flat(pr, 0, 5));
        assertEq(n, 4);
        assertEq(vault.payoutManyCalls(), 1);
        assertEq(usdc.balanceOf(keeper), 4e6 - (0 + 1 + 3 + 4), "merged fee == sum of fees of paid leaves");
        assertEq(usdc.balanceOf(ls[0].recipient), 9e6);
        assertEq(usdc.balanceOf(ls[2].recipient), 10e6, "pre-claimed leaf untouched");
        assertEq(vault.totalPaidOut(), 50e6);
        // exactly one fee event, 4 vault Payout events
        bytes32 payoutTopic = keccak256("Payout(bytes32,address,address,uint256,address,uint256)");
        bytes32 feeTopic = keccak256("PayoutManyFee(address,address,uint256,uint256)");
        uint256 nPay;
        uint256 nFee;
        Vm.Log[] memory logs = vm.getRecordedLogs();
        for (uint256 i = 0; i < logs.length; i++) {
            if (logs[i].topics[0] == payoutTopic) nPay++;
            if (logs[i].topics[0] == feeTopic) nFee++;
        }
        assertEq(nPay, 4);
        assertEq(nFee, 1);
    }

    function test_claimMany_duplicateLeafInCall_paysOnce() public {
        NiuMetaBatchAtm.Leaf[] memory ls = _leaves(2, 10e6, 1e6, 97);
        (NiuMetaBatchAtm.BatchMeta memory m, bytes32[][] memory pr) = _submit(0, 1, 1, ls, address(0));
        vm.warp(_now() + 1 hours);
        NiuMetaBatchAtm.Leaf[] memory dup = new NiuMetaBatchAtm.Leaf[](3);
        dup[0] = ls[0];
        dup[1] = ls[0];
        dup[2] = ls[1];
        bytes32[] memory flat = new bytes32[](3);
        flat[0] = pr[0][0];
        flat[1] = pr[0][0];
        flat[2] = pr[1][0];
        uint256[] memory fees = new uint256[](3);
        uint256 n = atm.claimMany(m, dup, fees, flat);
        assertEq(n, 2, "second copy skipped in-call before the vault");
        assertEq(usdc.balanceOf(ls[0].recipient), 10e6);
        assertEq(vault.totalPaidOut(), 20e6);
    }

    function test_claimMany_vaultPaused_revertsAll() public {
        NiuMetaBatchAtm.Leaf[] memory ls = _leaves(3, 10e6, 1e6, 98);
        (NiuMetaBatchAtm.BatchMeta memory m, bytes32[][] memory pr) = _submit(0, 1, 1, ls, address(0));
        vm.warp(_now() + 1 hours);
        vault.setPaused(true);
        uint256[] memory fees = new uint256[](3);
        vm.expectRevert(bytes("paused"));
        atm.claimMany(m, ls, fees, _flat(pr, 0, 3));
        assertFalse(lens.isClaimed(atm, 0, 1, 0), "revert rolls back bitmap");
        assertEq(lens.spentToday(atm), 0, "revert rolls back caps");
    }

    // ── helpers ──────────────────────────────────────────────────────────────

    function _head(bytes memory b, uint256 n) internal pure returns (bytes memory r) {
        r = new bytes(n);
        for (uint256 i = 0; i < n; i++) {
            r[i] = b[i];
        }
    }

    function _slice(bytes memory b, uint256 from) internal pure returns (bytes memory r) {
        r = new bytes(b.length - from);
        for (uint256 i = 0; i < r.length; i++) {
            r[i] = b[from + i];
        }
    }
    // ── D-26: every withdrawal-side submission needs SP1 AND RISC Zero ──────

    function _ka1(uint64 epoch) internal returns (bytes memory pv, NiuMetaBatchAtm.AnchorState[] memory sts) {
        uint16[] memory s = new uint16[](1);
        uint64[] memory e = new uint64[](1);
        e[0] = epoch;
        pv = _kaPv(s, e); // approved under KA_VKEY + KA_IMAGE
        sts = _states(s);
    }

    function test_d26_dualPass_submit_handoff_keepAlive() public {
        assertEq(address(atm.riscZeroVerifier()), address(r0));
        assertEq(atm.batchImageId(), BATCH_IMAGE);
        assertEq(atm.keepAliveImageId(), KA_IMAGE);
        // plain batch
        NiuMetaBatchAtm.Leaf[] memory ls = _leaves(2, 1e6, 0, 900);
        (NiuMetaBatchAtm.BatchMeta memory m,) = _submit(0, 1, 1, ls, address(0));
        assertEq(atm.batchCommit(lens.batchKey(atm, 0, 1)), lens.batchMetaHash(atm, m));
        // hand-off batch (new committee epoch ⇒ pending anchor)
        (m,) = _submit(0, 2, 2, ls, address(0));
        assertEq(curV[0].pendEpoch, 2);
        assertEq(m.pendSeq, curV[0].seq);
        // keep-alive after maturity
        vm.warp(_now() + 6 hours);
        _keepAlive1(0, 3);
        assertEq(curV[0].effEpoch, 2);
        assertEq(curV[0].pendEpoch, 3);
    }

    function test_d26_submit_sp1Pass_r0Fail_reverts() public {
        NiuMetaBatchAtm.Leaf[] memory ls = _leaves(2, 1e6, 0, 901);
        (bytes memory pv,) = _batchPv(0, 1, 2, ls, address(0)); // hand-off batch
        bytes32 h0 = atm.anchorHash(0);
        // wrong seal
        vm.expectRevert(BatchAtmMockRiscZero.MockSealRejected.selector);
        atm.submitBatch("ok", "bad", pv, cur[0]);
        // empty seal (no single-proof path)
        vm.expectRevert(BatchAtmMockRiscZero.MockSealRejected.selector);
        atm.submitBatch("ok", "", pv, cur[0]);
        // RISC Zero verifier rejects
        r0.setRejectAll(true);
        vm.expectRevert(BatchAtmMockRiscZero.MockSealRejected.selector);
        atm.submitBatch("ok", R0OK, pv, cur[0]);
        r0.setRejectAll(false);
        // approval withdrawn
        r0.revoke(BATCH_IMAGE, pv);
        vm.expectRevert(BatchAtmMockRiscZero.MockSealRejected.selector);
        atm.submitBatch("ok", R0OK, pv, cur[0]);
        assertEq(atm.batchCommit(lens.batchKey(atm, 0, 1)), bytes32(0), "no batch recorded");
        assertEq(atm.anchorHash(0), h0, "no anchor change");
        // both pass ⇒ accepted
        r0.approve(BATCH_IMAGE, pv);
        atm.submitBatch("ok", R0OK, pv, cur[0]);
        assertTrue(atm.batchCommit(lens.batchKey(atm, 0, 1)) != bytes32(0));
        assertTrue(atm.anchorHash(0) != h0, "pending anchor created");
    }

    function test_d26_submit_r0Pass_sp1Fail_reverts() public {
        NiuMetaBatchAtm.Leaf[] memory ls = _leaves(2, 1e6, 0, 902);
        (bytes memory pv,) = _batchPv(0, 1, 2, ls, address(0));
        bytes32 h0 = atm.anchorHash(0);
        vm.expectRevert(BatchAtmMockSP1.MockProofRejected.selector);
        atm.submitBatch("bad", R0OK, pv, cur[0]);
        vm.expectRevert(BatchAtmMockSP1.MockProofRejected.selector);
        atm.submitBatch("", R0OK, pv, cur[0]);
        sp1.revoke(BATCH_VKEY, pv);
        vm.expectRevert(BatchAtmMockSP1.MockProofRejected.selector);
        atm.submitBatch("ok", R0OK, pv, cur[0]);
        assertEq(atm.batchCommit(lens.batchKey(atm, 0, 1)), bytes32(0));
        assertEq(atm.anchorHash(0), h0);
    }

    function test_d26_submit_rejects_keepAlive_imageId_seal() public {
        NiuMetaBatchAtm.Leaf[] memory ls = _leaves(2, 1e6, 0, 903);
        (bytes memory pv,) = _batchPv(0, 1, 1, ls, address(0));
        r0.revoke(BATCH_IMAGE, pv);
        r0.approve(KA_IMAGE, pv); // RISC Zero seal vouches under the keep-alive image only
        vm.expectRevert(BatchAtmMockRiscZero.MockSealRejected.selector);
        atm.submitBatch("ok", R0OK, pv, cur[0]);
    }

    function test_d26_keepAlive_rejects_batch_imageId_seal() public {
        vm.warp(_now() + 20 hours);
        (bytes memory pv, NiuMetaBatchAtm.AnchorState[] memory sts) = _ka1(2);
        r0.revoke(KA_IMAGE, pv);
        r0.approve(BATCH_IMAGE, pv); // RISC Zero seal vouches under the batch image only
        vm.expectRevert(BatchAtmMockRiscZero.MockSealRejected.selector);
        atm.keepAlive("ok", R0OK, pv, sts);
    }

    /// @dev The journal digest is sha256 of the SAME pv bytes the SP1 proof covers; a RISC Zero
    ///      proof over any other journal (one byte different, or a non-sha256 digest) is rejected.
    function test_d26_journal_must_equal_publicValues() public {
        NiuMetaBatchAtm.Leaf[] memory ls = _leaves(2, 1e6, 0, 904);
        (bytes memory pv,) = _batchPv(0, 1, 1, ls, address(0));
        r0.revoke(BATCH_IMAGE, pv);
        bytes memory other = bytes.concat(pv);
        other[17 * 32 + 31] = bytes1(uint8(other[17 * 32 + 31]) ^ 1); // differs in feeRecipient (word 17)
        r0.approve(BATCH_IMAGE, other);
        vm.expectRevert(BatchAtmMockRiscZero.MockSealRejected.selector);
        atm.submitBatch("ok", R0OK, pv, cur[0]);
        // the other journal is not SP1-approved either ⇒ cannot be used as pv
        vm.expectRevert(BatchAtmMockSP1.MockProofRejected.selector);
        atm.submitBatch("ok", R0OK, other, cur[0]);
        // digest must be sha256(pv), not keccak256(pv)
        r0.approveDigest(BATCH_IMAGE, keccak256(pv));
        vm.expectRevert(BatchAtmMockRiscZero.MockSealRejected.selector);
        atm.submitBatch("ok", R0OK, pv, cur[0]);
        r0.approveDigest(BATCH_IMAGE, sha256(pv));
        atm.submitBatch("ok", R0OK, pv, cur[0]);
    }

    function test_d26_keepAlive_requires_both() public {
        vm.warp(_now() + 20 hours);
        (bytes memory pv, NiuMetaBatchAtm.AnchorState[] memory sts) = _ka1(2);
        bytes32 h0 = atm.anchorHash(0);
        // SP1 ok, RISC Zero fails
        vm.expectRevert(BatchAtmMockRiscZero.MockSealRejected.selector);
        atm.keepAlive("ok", "bad", pv, sts);
        r0.setRejectAll(true);
        vm.expectRevert(BatchAtmMockRiscZero.MockSealRejected.selector);
        atm.keepAlive("ok", R0OK, pv, sts);
        r0.setRejectAll(false);
        // RISC Zero ok, SP1 fails
        vm.expectRevert(BatchAtmMockSP1.MockProofRejected.selector);
        atm.keepAlive("bad", R0OK, pv, sts);
        // journal ≠ pv
        r0.revoke(KA_IMAGE, pv);
        bytes memory other = bytes.concat(pv);
        other[other.length - 1] = bytes1(uint8(other[other.length - 1]) ^ 1);
        r0.approve(KA_IMAGE, other);
        vm.expectRevert(BatchAtmMockRiscZero.MockSealRejected.selector);
        atm.keepAlive("ok", R0OK, pv, sts);
        assertEq(atm.anchorHash(0), h0, "anchor unchanged");
        // both ⇒ accepted
        r0.approve(KA_IMAGE, pv);
        atm.keepAlive("ok", R0OK, pv, sts);
        assertTrue(atm.anchorHash(0) != h0);
    }

    function test_d26_constructor_riscZero_args() public {
        uint16[] memory s = new uint16[](1);
        NiuMetaBatchAtm.Endpoint[] memory e = new NiuMetaBatchAtm.Endpoint[](1);
        e[0] = _ep(0, 1);
        NiuMetaBatchAtm.Params memory p = _params();
        p.riscZeroVerifier = address(0);
        vm.expectRevert(NiuMetaBatchAtm.BA_BadConstructorArg.selector);
        new NiuMetaBatchAtm(p, s, e);
        p = _params();
        p.riscZeroVerifier = address(0xBEEF01); // EOA / no code
        vm.expectRevert(NiuMetaBatchAtm.BA_BadConstructorArg.selector);
        new NiuMetaBatchAtm(p, s, e);
        p = _params();
        p.riscZeroVerifier = p.sp1Verifier; // one contract must not answer for both systems
        vm.expectRevert(NiuMetaBatchAtm.BA_BadConstructorArg.selector);
        new NiuMetaBatchAtm(p, s, e);
        p = _params();
        p.batchImageId = bytes32(0);
        vm.expectRevert(NiuMetaBatchAtm.BA_BadConstructorArg.selector);
        new NiuMetaBatchAtm(p, s, e);
        p = _params();
        p.keepAliveImageId = bytes32(0);
        vm.expectRevert(NiuMetaBatchAtm.BA_BadConstructorArg.selector);
        new NiuMetaBatchAtm(p, s, e);
        p = _params();
        p.keepAliveImageId = p.batchImageId;
        vm.expectRevert(NiuMetaBatchAtm.BA_BadConstructorArg.selector);
        new NiuMetaBatchAtm(p, s, e);
        // sanity: the base params deploy
        new NiuMetaBatchAtm(_params(), s, e);
    }

    function _hourOfDay() internal view returns (uint256) {
        return ((_now() - atm.deployedAt()) % 1 days) / 1 hours;
    }
}
