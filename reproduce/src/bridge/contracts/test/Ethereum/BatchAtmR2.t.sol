// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {NiuMetaBatchAtm} from "../../src/Ethereum/NiuMetaBatchAtm.sol";
import {BatchAtmBase} from "./BatchAtmBase.sol";

/// @notice atm side of design §15 R2-a / R2-b and P4-B G-1, G-3′, G-4, G-7, G-16 (pv v3, P3-A §10).
contract BatchAtmR2Test is BatchAtmBase {
    NiuMetaBatchAtm.BatchMeta internal noMeta;

    function _claimMany(NiuMetaBatchAtm.BatchMeta memory m, NiuMetaBatchAtm.Leaf[] memory ls, bytes32[][] memory pr)
        internal
        returns (uint256)
    {
        uint256[] memory fees = new uint256[](ls.length);
        return atm.claimMany(m, ls, fees, _flat(pr, 0, ls.length));
    }

    // ── G-1 leaf expiry ──────────────────────────────────────────────────────

    function test_g1_expiredLeaf_claimReverts_claimManySkips() public {
        leafNotAfter = uint64(_now() + 2 hours);
        NiuMetaBatchAtm.Leaf[] memory ls = _leaves(2, 1e6, 0, 1001);
        (NiuMetaBatchAtm.BatchMeta memory m, bytes32[][] memory pr) = _submit(0, 1, 1, ls, address(0));
        vm.warp(_now() + 2 hours); // exactly claimNotAfter: still claimable
        atm.claim(m, ls[0], 0, pr[0]);
        vm.warp(_now() + 1);
        vm.expectRevert(NiuMetaBatchAtm.BA_LeafExpired.selector);
        atm.claim(m, ls[1], 0, pr[1]);
        NiuMetaBatchAtm.Leaf[] memory one = new NiuMetaBatchAtm.Leaf[](1);
        bytes32[][] memory p1 = new bytes32[][](1);
        one[0] = ls[1];
        p1[0] = pr[1];
        assertEq(_claimMany(m, one, p1), 0, "expired skipped");
        assertFalse(lens.isClaimed(atm, 0, 1, 1));
        // the unpaid id stays unpaid forever on this atm ⇒ NiuMeta refund by storage proof (vault slot 8)
        assertFalse(vault.withdrawalPaid(ls[1].withdrawalId));
    }

    function test_g1_claimNotAfterIsInLeafHash() public {
        leafNotAfter = uint64(_now() + 1 days);
        NiuMetaBatchAtm.Leaf[] memory ls = _leaves(1, 1e6, 0, 1002);
        (NiuMetaBatchAtm.BatchMeta memory m, bytes32[][] memory pr) = _submit(0, 1, 1, ls, address(0));
        vm.warp(_now() + 1 hours);
        ls[0].claimNotAfter -= 1; // change the deadline ⇒ different leaf
        vm.expectRevert(NiuMetaBatchAtm.BA_BadMerklePath.selector);
        atm.claim(m, ls[0], 0, pr[0]);
    }

    // ── R2-a sealed total ────────────────────────────────────────────────────

    function test_r2a_sealedTotal_bindsClaims_andRaisesMonotonically() public {
        pvSealed = 3e6;
        NiuMetaBatchAtm.Leaf[] memory ls = _leaves(4, 1e6, 0, 1101);
        (NiuMetaBatchAtm.BatchMeta memory m, bytes32[][] memory pr) = _submit(0, 1, 1, ls, address(0));
        (uint256 sMax, uint256 paid) = (atm.shardSealed(0), vault.paidByShard(0));
        assertEq(sMax, 3e6);
        assertEq(paid, 0);
        vm.warp(_now() + 1 hours);
        atm.claim(m, ls[0], 0, pr[0]);
        assertEq(_claimMany(m, ls, pr), 2, "only 2 more fit under S");
        vm.expectRevert(NiuMetaBatchAtm.BA_SealedTotalExceeded.selector);
        atm.claim(m, ls[3], 0, pr[3]);
        // a later proof with a LOWER S never lowers the stored maximum
        pvSealed = 1e6;
        _submit(0, 2, 1, _leaves(1, 1e6, 0, 1102), address(0));
        sMax = atm.shardSealed(0);
        assertEq(sMax, 3e6);
        // a 0-hop keep-alive raising S is accepted and unblocks the leaf
        kaSealed = 10e6;
        _keepAlive1(0, 1);
        (sMax, paid) = (atm.shardSealed(0), vault.paidByShard(0));
        assertEq(sMax, 10e6);
        assertEq(paid, 3e6);
        atm.claim(m, ls[3], 0, pr[3]);
    }

    function test_r2a_keepAlive0hop_noopRejected() public {
        kaSealed = 0; // does not raise S, no halt
        uint16[] memory s = new uint16[](1);
        uint64[] memory e = new uint64[](1);
        e[0] = 1;
        bytes memory pv = _kaPv(s, e);
        NiuMetaBatchAtm.AnchorState[] memory sts = _states(s);
        vm.expectRevert(NiuMetaBatchAtm.BA_KeepAliveNoop.selector);
        atm.keepAlive("ok", R0OK, pv, sts);
    }

    function test_r2a_badStatusWords_rejected() public {
        pvFlags = 2; // reserved bit
        (bytes memory pv,) = _batchPv(0, 1, 1, _leaves(1, 1e6, 0, 1103), address(0));
        vm.expectRevert(NiuMetaBatchAtm.BA_BadBatchFields.selector);
        atm.submitBatch("ok", R0OK, pv, cur[0]);
        pvFlags = 0;
        pvSealed = uint256(type(uint128).max) + 1;
        (pv,) = _batchPv(0, 1, 1, _leaves(1, 1e6, 0, 1103), address(0));
        vm.expectRevert(NiuMetaBatchAtm.BA_BadBatchFields.selector);
        atm.submitBatch("ok", R0OK, pv, cur[0]);
    }

    // ── R2-b automatic halt ──────────────────────────────────────────────────

    function test_r2b_haltBatch_freezesAllClaims_isNeverClaimable_govUnhalts() public {
        NiuMetaBatchAtm.Leaf[] memory ok = _leaves(1, 1e6, 0, 1201);
        (NiuMetaBatchAtm.BatchMeta memory mOk, bytes32[][] memory pOk) = _submit(0, 1, 1, ok, address(0));
        // a halted status arrives with the next batch; no co-signature needed
        pvFlags = 1;
        NiuMetaBatchAtm.Leaf[] memory hl = _leaves(1, 1e6, 0, 1202);
        (bytes memory pv, bytes32[][] memory pH) = _batchPv(0, 2, 1, hl, address(0));
        vm.recordLogs();
        atm.submitBatch("ok", R0OK, pv, cur[0]);
        _absorb(vm.getRecordedLogs());
        assertTrue(atm.halted());
        assertEq(atm.batchCommit(lens.batchKey(atm, 0, 2)), keccak256("NiuMeta_EthWithdrawBatch_VOIDED"));
        vm.warp(_now() + 1 hours);
        // claims of the earlier, still-in-delay batch are stopped
        vm.expectRevert(NiuMetaBatchAtm.BA_Halted.selector);
        atm.claim(mOk, ok[0], 0, pOk[0]);
        vm.expectRevert(NiuMetaBatchAtm.BA_Halted.selector);
        _claimMany(mOk, ok, pOk);
        // the halt batch itself cannot be resubmitted / claimed
        vm.expectRevert(NiuMetaBatchAtm.BA_DuplicateBatch.selector);
        atm.submitBatch("ok", R0OK, pv, cur[0]);
        NiuMetaBatchAtm.BatchMeta memory fake = abi.decode(abi.encode(mOk), (NiuMetaBatchAtm.BatchMeta));
        fake.batchSeq = 2;
        vm.expectRevert(NiuMetaBatchAtm.BA_UnknownBatch.selector);
        atm.claim(fake, hl[0], 0, pH[0]);
        // proofs keep flowing (anchors must not age out while halted)
        pvFlags = 0;
        _submit(0, 3, 1, _leaves(1, 1e6, 0, 1203), address(0));
        // only governance lifts it
        vm.expectRevert(NiuMetaBatchAtm.BA_NotGovernance.selector);
        atm.unhalt();
        vm.prank(address(gov));
        atm.unhalt();
        assertFalse(atm.halted());
        assertEq(atm.lastUnhaltAt(), _now());
        atm.claim(mOk, ok[0], 0, pOk[0]);
        vm.prank(address(gov));
        vm.expectRevert(NiuMetaBatchAtm.BA_NotHalted.selector);
        atm.unhalt();
    }

    function test_r2b_staleHaltEvidence_cannotReHalt_freshCan() public {
        pvFlags = 1;
        pvStatusTime = uint64(_now());
        _submit(0, 1, 1, _leaves(1, 1e6, 0, 1301), address(0));
        assertTrue(atm.halted());
        vm.warp(_now() + 10);
        vm.prank(address(gov));
        atm.unhalt();
        // another halt batch whose NiuMeta status time is not newer than the unhalt: recorded VOIDED,
        // but the atm stays running (replay of old evidence cannot re-halt)
        pvStatusTime = uint64(_now());
        _submit(0, 2, 1, _leaves(1, 1e6, 0, 1302), address(0));
        assertFalse(atm.halted());
        // 0-hop keep-alive halt from the current committee epoch (started before the unhalt): noop
        kaFlags = 1;
        uint16[] memory s = new uint16[](1);
        uint64[] memory e = new uint64[](1);
        e[0] = 1;
        bytes memory kpv = _kaPv(s, e);
        NiuMetaBatchAtm.AnchorState[] memory sts = _states(s);
        vm.expectRevert(NiuMetaBatchAtm.BA_KeepAliveNoop.selector);
        atm.keepAlive("ok", R0OK, kpv, sts);
        // fresh evidence halts again
        vm.warp(_now() + 1);
        pvStatusTime = uint64(_now());
        _submit(0, 3, 1, _leaves(1, 1e6, 0, 1303), address(0));
        assertTrue(atm.halted());
    }

    function test_r2b_keepAliveHalt_withHandoff() public {
        kaFlags = 1;
        _keepAlive1(0, 2);
        assertTrue(atm.halted());
        assertEq(curV[0].pendEpoch, 2, "anchor still advances");
    }

    // ── G-3′ anchor delay vs batch delay ─────────────────────────────────────

    function test_g3prime_anchorDelay6h_batchDelay1h() public {
        NiuMetaBatchAtm.Leaf[] memory a = _leaves(1, 1e6, 0, 1401);
        (NiuMetaBatchAtm.BatchMeta memory mA,) = _submit(0, 1, 1, a, address(0));
        assertEq(mA.readyAt, _now() + 1 hours, "same-epoch batch: 1 h");
        NiuMetaBatchAtm.Leaf[] memory b = _leaves(1, 1e6, 0, 1402);
        (NiuMetaBatchAtm.BatchMeta memory mB, bytes32[][] memory pB) = _submit(0, 2, 2, b, address(0));
        assertEq(mB.readyAt, _now() + 6 hours, "hand-off batch waits for the 6 h anchor");
        assertEq(curV[0].pendReadyAt, _now() + 6 hours);
        vm.warp(_now() + 6 hours - 1);
        vm.expectRevert(NiuMetaBatchAtm.BA_NotReady.selector);
        atm.claim(mB, b[0], 0, pB[0]);
        vm.warp(_now() + 1);
        atm.claim(mB, b[0], 0, pB[0]);
    }

    function test_g3prime_constructorFloor() public {
        NiuMetaBatchAtm.Params memory p = _params();
        uint16[] memory s = new uint16[](1);
        NiuMetaBatchAtm.Endpoint[] memory e = new NiuMetaBatchAtm.Endpoint[](1);
        e[0] = _ep(0, 1);
        p.anchorDelay = 6 hours - 1;
        vm.expectRevert(NiuMetaBatchAtm.BA_BadConstructorArg.selector);
        new NiuMetaBatchAtm(p, s, e);
        p.anchorDelay = 6 hours;
        p.claimDelay = 7 hours;
        p.largeClaimDelay = 1 days;
        vm.expectRevert(NiuMetaBatchAtm.BA_BadConstructorArg.selector);
        new NiuMetaBatchAtm(p, s, e);
        // pkRoot is mandatory in genesis endpoints
        p = _params();
        e[0].pkRoot = bytes32(0);
        vm.expectRevert(NiuMetaBatchAtm.BA_BadConstructorArg.selector);
        new NiuMetaBatchAtm(p, s, e);
    }

    // ── G-4 previous committee rollback ──────────────────────────────────────

    /// @dev Forged epoch 2 becomes effective; its batches (created / joined the transition AND built on
    ///      it after promotion) are all killed by the previous committee's ROLLBACK.
    function test_g4_rollback_killsAllBatchesOfRolledBackAnchor() public {
        bytes32 honest = cur[0].effCommit;
        NiuMetaBatchAtm.Leaf[] memory l1 = _leaves(1, 1e6, 0, 1501);
        (NiuMetaBatchAtm.BatchMeta memory m1, bytes32[][] memory p1) = _submit(0, 1, 2, l1, address(0)); // creates pending
        vm.warp(_now() + 6 hours);
        NiuMetaBatchAtm.Leaf[] memory l2 = _leaves(1, 1e6, 0, 1502);
        (NiuMetaBatchAtm.BatchMeta memory m2, bytes32[][] memory p2) = _submit(0, 2, 2, l2, address(0)); // case (a)
        assertEq(curV[0].prevCommit, honest, "promotion keeps the previous anchor");
        assertEq(m2.pendSeq, curV[0].effSeq, "case (a) batch depends on the eff transition");
        // honest batch on the genesis anchor before the forgery stays valid
        // effective (forged) committee cannot roll back
        NiuMetaBatchAtm.GuardIntent memory it =
            _intent(4, 0, curV[0].effCommit, curV[0].effSeq, keccak256("rb-1"));
        bytes memory cs_it_0 = _cosign(it, 0);
        vm.expectRevert(NiuMetaBatchAtm.BA_GuardRoleNotAllowed.selector);
        atm.guardWithThreshold(it, cs_it_0, cur[0], noMeta);
        // previous committee of ANOTHER shard cannot either
        auth.setRole(2);
        bytes memory cs_it_1 = _cosign(it, 1);
        vm.expectRevert(NiuMetaBatchAtm.BA_GuardRoleNotAllowed.selector);
        atm.guardWithThreshold(it, cs_it_1, cur[0], noMeta);
        // wrong target
        NiuMetaBatchAtm.GuardIntent memory bad = _intent(4, 0, keccak256("x"), curV[0].effSeq, keccak256("rb-x"));
        bytes memory cs_bad_0 = _cosign(bad, 0);
        vm.expectRevert(NiuMetaBatchAtm.BA_GuardTargetMismatch.selector);
        atm.guardWithThreshold(bad, cs_bad_0, cur[0], noMeta);
        _guard(it, noMeta);
        assertEq(curV[0].effCommit, honest);
        assertEq(curV[0].prevCommit, bytes32(0));
        assertTrue(atm.isFrozen(0));
        vm.prank(address(gov));
        atm.unfreeze(0);
        vm.warp(_now() + 1 hours);
        vm.expectRevert(NiuMetaBatchAtm.BA_TransitionVoided.selector);
        atm.claim(m1, l1[0], 0, p1[0]);
        vm.expectRevert(NiuMetaBatchAtm.BA_TransitionVoided.selector);
        atm.claim(m2, l2[0], 0, p2[0]);
        // a second rollback is impossible (no previous any more)
        NiuMetaBatchAtm.GuardIntent memory again =
            _intent(4, 0, curV[0].effCommit, curV[0].effSeq, keccak256("rb-2"));
        bytes memory cs_again_0 = _cosign(again, 0);
        vm.expectRevert(NiuMetaBatchAtm.BA_NoPrevious.selector);
        atm.guardWithThreshold(again, cs_again_0, cur[0], noMeta);
        // the shard continues from the honest anchor
        auth.setRole(1);
        _keepAlive1(0, 3);
        assertEq(curV[0].pendEpoch, 3);
    }

    function test_g4_rollback_genesisHasNoPrevious() public {
        auth.setRole(2);
        NiuMetaBatchAtm.GuardIntent memory it = _intent(4, 0, curV[0].effCommit, 0, keccak256("rb-g"));
        bytes memory cs_it_0 = _cosign(it, 0);
        vm.expectRevert(NiuMetaBatchAtm.BA_NoPrevious.selector);
        atm.guardWithThreshold(it, cs_it_0, cur[0], noMeta);
    }

    function test_g4_rollback_alsoVoidsPendingOnTop() public {
        _keepAlive1(0, 2);
        vm.warp(_now() + 6 hours);
        _keepAlive1(0, 3); // promotes 2, creates pending 3
        uint64 pend = curV[0].seq;
        NiuMetaBatchAtm.Leaf[] memory l = _leaves(1, 1e6, 0, 1601);
        (NiuMetaBatchAtm.BatchMeta memory m, bytes32[][] memory p) = _submit(0, 1, 3, l, address(0)); // joins pending 3
        auth.setRole(2);
        _guard(_intent(4, 0, curV[0].effCommit, curV[0].effSeq, keccak256("rb-p")), noMeta);
        assertEq(curV[0].pendCommit, bytes32(0));
        assertTrue(atm.voidedTransition(lens.batchKey(atm, 0, pend)));
        vm.prank(address(gov));
        atm.unfreeze(0);
        vm.warp(_now() + 7 hours);
        vm.expectRevert(NiuMetaBatchAtm.BA_TransitionVoided.selector);
        atm.claim(m, l[0], 0, p[0]);
    }

    /// @dev Replay: after VOID_PENDING (or ROLLBACK) + governance unfreeze, re-submitting the very same
    ///      proof must not recreate the voided anchor (it would otherwise get a fresh, un-voided seq).
    function test_voidedAnchor_cannotBeRecreatedByReplay() public {
        uint16[] memory s = new uint16[](1);
        uint64[] memory e = new uint64[](1);
        e[0] = 2;
        bytes memory pv = _kaPv(s, e);
        NiuMetaBatchAtm.AnchorState[] memory sts = _states(s);
        vm.recordLogs();
        atm.keepAlive("ok", R0OK, pv, sts);
        _absorb(vm.getRecordedLogs());
        _guard(_intent(2, 0, curV[0].pendCommit, curV[0].seq, keccak256("rp-void")), noMeta);
        vm.prank(address(gov));
        atm.unfreeze(0);
        sts = _states(s);
        vm.expectRevert(NiuMetaBatchAtm.BA_TransitionVoided.selector);
        atm.keepAlive("ok", R0OK, pv, sts);
        // a batch proof to the same voided endpoint is refused too
        (bytes memory bpv,) = _batchPv(0, 1, 2, _leaves(1, 1e6, 0, 1901), address(0));
        vm.expectRevert(NiuMetaBatchAtm.BA_TransitionVoided.selector);
        atm.submitBatch("ok", R0OK, bpv, cur[0]);
        // an honest different endpoint still works
        _keepAlive1(0, 3);
        assertEq(curV[0].pendEpoch, 3);
    }

    function test_rolledBackAnchor_cannotBeRecreatedByReplay() public {
        (bytes memory bpv,) = _batchPv(0, 1, 2, _leaves(1, 1e6, 0, 1902), address(0));
        NiuMetaBatchAtm.AnchorState memory st0 = cur[0];
        vm.recordLogs();
        atm.submitBatch("ok", R0OK, bpv, st0);
        _absorb(vm.getRecordedLogs());
        vm.warp(_now() + 6 hours);
        _keepAlive1(0, 3); // promotes epoch 2 (prev = genesis), pending 3
        auth.setRole(2);
        _guard(_intent(4, 0, curV[0].effCommit, curV[0].effSeq, keccak256("rp-rb")), noMeta);
        vm.prank(address(gov));
        atm.unfreeze(0);
        auth.setRole(1);
        // replay of the batch that created epoch 2 (prev anchor = genesis again) is refused
        (bpv,) = _batchPv(0, 9, 2, _leaves(1, 1e6, 0, 1903), address(0));
        vm.expectRevert(NiuMetaBatchAtm.BA_TransitionVoided.selector);
        atm.submitBatch("ok", R0OK, bpv, cur[0]);
        // and the pending 3 that sat on the rolled-back anchor cannot come back from genesis either
        uint16[] memory s = new uint16[](1);
        uint64[] memory e = new uint64[](1);
        e[0] = 3;
        bytes memory kpv = _kaPv(s, e);
        NiuMetaBatchAtm.AnchorState[] memory sts = _states(s);
        vm.expectRevert(NiuMetaBatchAtm.BA_TransitionVoided.selector);
        atm.keepAlive("ok", R0OK, kpv, sts);
    }

    // ── U-7 × G-4 × H-2: frozen shard keep-alive ─────────────────────────────

    /// @dev Epoch-2 committee B effective on shard 0 (prev = genesis A), then frozen.
    function _promoteBThenFreeze() internal {
        _keepAlive1(0, 2);
        vm.warp(_now() + 6 hours);
        kaSealed = 1; // 0-hop status entry that raises S ⇒ accepted, promotes B
        _keepAlive1(0, 2);
        kaSealed = 0;
        assertEq(curV[0].effEpoch, 2);
        assertTrue(curV[0].prevCommit != bytes32(0));
        _guard(_intent(1, 0, 0, 0, keccak256("u7-freeze")), noMeta);
        assertTrue(atm.isFrozen(0));
    }

    /// @dev Same-committee endpoint for epoch `epoch` (roots of `from`).
    function _sameCommittee(uint64 from, uint64 epoch) internal returns (NiuMetaBatchAtm.Endpoint memory e) {
        NiuMetaBatchAtm.Endpoint memory f = _ep(0, from);
        e = NiuMetaBatchAtm.Endpoint({
            epoch: epoch, committeeRoot: f.committeeRoot, pkRoot: f.pkRoot, startHeight: epoch * 1000, startTime: uint64(_now())
        });
        eps[0][epoch] = e;
    }

    function _kaFrozen(uint64 epoch) internal {
        uint16[] memory s = new uint16[](1);
        uint64[] memory e = new uint64[](1);
        e[0] = epoch;
        bytes memory pv = _kaPv(s, e);
        NiuMetaBatchAtm.AnchorState[] memory sts = _states(s);
        vm.recordLogs();
        atm.keepAlive("ok", R0OK, pv, sts);
        _absorb(vm.getRecordedLogs());
    }

    function test_u7_frozen_sameCommitteeKeepAlive_refreshesInPlace_prevIntact() public {
        _promoteBThenFreeze();
        bytes32 prevBefore = curV[0].prevCommit;
        uint64 effSeqBefore = curV[0].effSeq;
        vm.warp(_now() + 3 days);
        _sameCommittee(2, 3);
        _kaFrozen(3); // proof says committee_unchanged = 1
        assertEq(curV[0].effEpoch, 3, "refreshed in place");
        assertEq(curV[0].effTime, _now(), "anchor age reset");
        assertEq(curV[0].pendCommit, bytes32(0), "no pending");
        assertEq(curV[0].prevCommit, prevBefore, "rollback slot untouched");
        assertEq(curV[0].effSeq, effSeqBefore);
        assertTrue(atm.isFrozen(0), "still frozen");
        // previous committee can still roll back the (refreshed) effective anchor
        auth.setRole(2);
        _guard(_intent(4, 0, curV[0].effCommit, curV[0].effSeq, keccak256("u7-rb")), noMeta);
        assertEq(curV[0].effCommit, prevBefore);
        // neither the refreshed nor the superseded endpoint of the rolled-back committee comes back
        vm.prank(address(gov));
        atm.unfreeze(0);
        auth.setRole(1);
        uint16[] memory s = new uint16[](1);
        uint64[] memory e = new uint64[](1);
        e[0] = 2;
        bytes memory pv = _kaPv(s, e);
        NiuMetaBatchAtm.AnchorState[] memory sts = _states(s);
        vm.expectRevert(NiuMetaBatchAtm.BA_TransitionVoided.selector);
        atm.keepAlive("ok", R0OK, pv, sts);
        e[0] = 3;
        pv = _kaPv(s, e);
        vm.expectRevert(NiuMetaBatchAtm.BA_TransitionVoided.selector);
        atm.keepAlive("ok", R0OK, pv, sts);
    }

    /// @notice H-2 (option B): on a frozen shard a committee change is a normal PENDING hand-off (it used to be
    ///         refused); batches stay blocked, the pending is voidable while frozen and its commitment never
    ///         comes back. The U-7 flag still has to be well-formed.
    function test_h2_frozen_committeeChange_isVoidablePending() public {
        _promoteBThenFreeze();
        // malformed flag value is still rejected
        _sameCommittee(2, 4);
        kaUnchangedOverride = 3; // = 2
        uint16[] memory s = new uint16[](1);
        uint64[] memory e = new uint64[](1);
        e[0] = 4;
        bytes memory pv = _kaPv(s, e);
        NiuMetaBatchAtm.AnchorState[] memory sts = _states(s);
        vm.expectRevert(NiuMetaBatchAtm.BA_BadBatchFields.selector);
        atm.keepAlive("ok", R0OK, pv, sts);
        kaUnchangedOverride = 0;
        // a NEW committee (honest guest: committee_unchanged = 0) ⇒ pending on the frozen shard
        _keepAlive1(0, 3);
        assertEq(curV[0].pendEpoch, 3, "pending created while frozen");
        assertEq(curV[0].effEpoch, 2);
        assertTrue(atm.isFrozen(0), "still frozen");
        // batches stay blocked on a frozen shard
        (bytes memory bpv,) = _batchPv(0, 1, 2, _leaves(1, 1e6, 0, 2001), address(0));
        vm.expectRevert(NiuMetaBatchAtm.BA_ShardFrozen.selector);
        atm.submitBatch("ok", R0OK, bpv, cur[0]);
        // the (suspicious) pending is voidable while frozen
        bytes32 p = curV[0].pendCommit;
        _guard(_intent(2, 0, p, curV[0].seq, keccak256("h2-void")), noMeta);
        assertEq(curV[0].pendCommit, bytes32(0));
        vm.warp(_now() + 7 hours);
        e[0] = 3;
        pv = _kaPv(s, e);
        sts = _states(s);
        vm.expectRevert(NiuMetaBatchAtm.BA_TransitionVoided.selector);
        atm.keepAlive("ok", R0OK, pv, sts);
        assertEq(curV[0].effEpoch, 2, "voided pending never promoted");
    }

    /// @notice H-2 (option B): a matured pending IS promoted on a frozen shard (anchors never age out because of
    ///         a freeze), but the previous committee — the ROLLBACK target — stays pinned while it holds stop
    ///         rights. If the promoted chain was forged (both guests broken and the pending window missed), the
    ///         pinned previous committee rolls back EVERYTHING promoted during the freeze: all those transitions
    ///         (and their batches) die and none of their commitments can be re-created. This is the protection the
    ///         old "no promotion while frozen" rule gave.
    function test_h2_frozen_promotes_prevPinned_rollbackKillsAllFrozenPromotions() public {
        _promoteBThenFreeze(); // eff B (epoch 2), prev A (genesis), frozen
        bytes32 prevA = curV[0].prevCommit;
        uint64 prevSeqA = curV[0].prevSeq;
        bytes32 effB = curV[0].effCommit;
        _keepAlive1(0, 3); // pending C
        vm.warp(_now() + 6 hours);
        _keepAlive1(0, 4); // promotes C (prev stays A), pending D
        assertEq(curV[0].effEpoch, 3, "promoted while frozen");
        assertEq(curV[0].prevCommit, prevA, "previous slot pinned");
        assertTrue(atm.voidedTransition(uint256(effB)), "superseded commitment recorded");
        bytes32 effC = curV[0].effCommit;
        vm.warp(_now() + 6 hours);
        _keepAlive1(0, 5); // promotes D, pending E
        assertEq(curV[0].effEpoch, 4);
        assertEq(curV[0].prevCommit, prevA);
        assertTrue(atm.isFrozen(0));
        // the pinned previous committee rolls back to A
        auth.setRole(2);
        uint64 seqTop = curV[0].seq;
        _guard(_intent(4, 0, curV[0].effCommit, curV[0].effSeq, keccak256("h2-rb")), noMeta);
        assertEq(curV[0].effCommit, prevA);
        assertEq(curV[0].pendCommit, bytes32(0));
        for (uint64 q = prevSeqA + 1; q <= seqTop; q++) {
            assertTrue(atm.voidedTransition(lens.batchKey(atm, 0, q)), "every frozen-period transition voided");
        }
        // none of the promoted commitments (B, C, D) comes back by replay
        auth.setRole(1);
        uint16[] memory s = new uint16[](1);
        uint64[] memory e = new uint64[](1);
        for (uint64 ep = 2; ep <= 4; ep++) {
            e[0] = ep;
            bytes memory pv = _kaPv(s, e);
            NiuMetaBatchAtm.AnchorState[] memory sts = _states(s);
            vm.expectRevert(NiuMetaBatchAtm.BA_TransitionVoided.selector);
            atm.keepAlive("ok", R0OK, pv, sts);
        }
        assertTrue(atm.voidedTransition(uint256(effC)));
    }

    /// @notice H-2: on a LIVE shard promotion still moves the previous slot (pinning only while frozen).
    function test_h2_liveShard_promotionMovesPrev() public {
        _keepAlive1(0, 2);
        vm.warp(_now() + 6 hours);
        _keepAlive1(0, 3); // promotes B (prev = A), pending C
        bytes32 effB = curV[0].effCommit;
        vm.warp(_now() + 6 hours);
        _keepAlive1(0, 4); // promotes C (prev = B)
        assertEq(curV[0].prevCommit, effB);
        assertFalse(atm.voidedTransition(uint256(effB)));
    }

    /// @dev Halt replay check on keep-alive uses the entry's status_time (+10).
    function test_r2b_keepAliveHalt_usesStatusTime() public {
        kaFlags = 1;
        kaStatusTime = uint64(_now());
        _keepAlive1(0, 2);
        assertTrue(atm.halted());
        vm.warp(_now() + 10);
        vm.prank(address(gov));
        atm.unhalt();
        vm.warp(_now() + 6 hours);
        // stale status time (≤ unhalt), even with a new committee epoch, does not re-halt
        kaStatusTime = uint64(atm.lastUnhaltAt());
        _keepAlive1(0, 3);
        assertFalse(atm.halted());
        vm.warp(_now() + 6 hours);
        kaStatusTime = uint64(_now());
        _keepAlive1(0, 4);
        assertTrue(atm.halted());
    }

    /// @dev keep-alive pv for one shard built on an explicit prev anchor (no promotion prediction).
    function _kaPvFrom(uint16[] memory s, uint64[] memory e, bytes32 prevAnchor) internal returns (bytes memory pv) {
        NiuMetaBatchAtm.Endpoint memory x = _ep(s[0], e[0]);
        pv = abi.encodePacked(
            keccak256("NiuMeta_EthAnchorKeepAlive_v3"),
            bytes32(uint256(0x0302)),
            bytes32(block.chainid),
            NET,
            bytes32(uint256(uint160(address(atm)))),
            bytes32(uint256(1))
        );
        pv = abi.encodePacked(
            pv,
            bytes32(uint256(s[0])),
            prevAnchor,
            bytes32(uint256(1000)),
            bytes32(uint256(x.epoch)),
            x.committeeRoot,
            x.pkRoot,
            bytes32(uint256(x.startHeight)),
            bytes32(uint256(x.startTime))
        );
        pv = abi.encodePacked(pv, bytes32(0), bytes32(0), bytes32(_now()), bytes32(uint256(1)));
        sp1.approve(KA_VKEY, pv);
        r0.approve(KA_IMAGE, pv);
    }

    /// @dev atm side of the vault-held R2-a counter: a second atm on the same vault sees the first
    ///      atm's payments.
    function test_r2a_claimUsesVaultCounter() public {
        pvSealed = 2e6;
        NiuMetaBatchAtm.Leaf[] memory ls = _leaves(3, 1e6, 0, 2101);
        (NiuMetaBatchAtm.BatchMeta memory m, bytes32[][] memory pr) = _submit(0, 1, 1, ls, address(0));
        vm.warp(_now() + 1 hours);
        vault.markShardPaid(0, 1e6); // another (earlier) atm paid 1 USDC on shard 0
        atm.claim(m, ls[0], 0, pr[0]);
        vm.expectRevert(NiuMetaBatchAtm.BA_SealedTotalExceeded.selector);
        atm.claim(m, ls[1], 0, pr[1]);
        assertEq(vault.paidByShard(0), 2e6);
    }

    /// @dev R-M3 gas probe: void a 64-leaf batch, seal all leaves in one call.
    function test_gas_rm3_voidAndSeal64() public {
        NiuMetaBatchAtm.Leaf[] memory ls = _leaves(64, 1e6, 0, 3001);
        (NiuMetaBatchAtm.BatchMeta memory m, bytes32[][] memory pr) = _submit(0, 1, 1, ls, address(0));
        NiuMetaBatchAtm.GuardIntent memory it =
            _intent(3, 0, atm.batchCommit(lens.batchKey(atm, 0, 1)), 1, keccak256("gas-void"));
        bytes memory cs = _cosign(it, 0);
        uint256 g = gasleft();
        atm.guardWithThreshold(it, cs, cur[0], m);
        emit log_named_uint("VOID_BATCH (64 leaves, popcount of 1 bitmap word) gas", g - gasleft());
        bytes32[] memory fp = _flat(pr, 0, 64);
        g = gasleft();
        atm.sealVoidedLeaves(m, ls, fp);
        uint256 used = g - gasleft();
        emit log_named_uint("sealVoidedLeaves 64 leaves gas", used);
        emit log_named_uint("  per leaf", used / 64);
        assertEq(atm.voidUnsealed(0), 0);
    }

    // ── G-16 target-shard committee only for void actions ────────────────────

    function test_g16_voidRequiresTargetShardCommittee() public {
        _deploy(2);
        NiuMetaBatchAtm.Leaf[] memory l = _leaves(1, 1e6, 0, 1701);
        (NiuMetaBatchAtm.BatchMeta memory m,) = _submit(0, 1, 1, l, address(0));
        bytes32 c = atm.batchCommit(lens.batchKey(atm, 0, 1));
        NiuMetaBatchAtm.GuardIntent memory it = _intent(3, 0, c, 1, keccak256("g16-b"));
        bytes memory cs_it_1 = _cosign(it, 1);
        vm.expectRevert(NiuMetaBatchAtm.BA_GuardRoleNotAllowed.selector);
        atm.guardWithThreshold(it, cs_it_1, cur[0], m);
        _keepAlive1(0, 2);
        NiuMetaBatchAtm.GuardIntent memory vp = _intent(2, 0, curV[0].pendCommit, curV[0].seq, keccak256("g16-p"));
        bytes memory cs_vp_1 = _cosign(vp, 1);
        vm.expectRevert(NiuMetaBatchAtm.BA_GuardRoleNotAllowed.selector);
        atm.guardWithThreshold(vp, cs_vp_1, cur[0], noMeta);
        // FREEZE stays cross-shard (incl. by a previous committee)
        auth.setRole(2);
        NiuMetaBatchAtm.GuardIntent memory fz = _intent(1, 0, 0, 0, keccak256("g16-f"));
        atm.guardWithThreshold(fz, _cosign(fz, 1), cur[0], noMeta);
        assertTrue(atm.isFrozen(0));
        // own-shard committee may void
        auth.setRole(1);
        vm.prank(address(gov));
        atm.unfreeze(0);
        _guard(it, m);
        assertEq(atm.batchCommit(lens.batchKey(atm, 0, 1)), keccak256("NiuMeta_EthWithdrawBatch_VOIDED"));
    }

    // ── G-7 leaf policy binding ──────────────────────────────────────────────

    function test_g7_policyDigestBound() public {
        (bytes memory pv,) = _batchPv(0, 1, 1, _leaves(1, 1e6, 0, 1801), address(0));
        // corrupt word 22 (policy digest)
        bytes memory bad = bytes.concat(_slice(pv, 0, 22 * 32), keccak256("other policy"));
        sp1.approve(BATCH_VKEY, bad);
        r0.approve(BATCH_IMAGE, bad);
        vm.expectRevert(NiuMetaBatchAtm.BA_PolicyMismatch.selector);
        atm.submitBatch("ok", R0OK, bad, cur[0]);
        assertEq(
            atm.policyDigest(),
            keccak256(
                abi.encode(
                    keccak256("NiuMeta_EthLeafPolicy_v1"),
                    uint64(atm.deployedAt()),
                    MIN_OUT,
                    HCAP0,
                    HCAP_STEP,
                    HCAP_FINAL,
                    uint64(30 days)
                )
            )
        );
    }

    function test_pvVersionWord_enforced() public {
        (bytes memory pv,) = _batchPv(0, 1, 1, _leaves(1, 1e6, 0, 1802), address(0));
        bytes memory bad = bytes.concat(_slice(pv, 0, 32), bytes32(uint256(0x0302)), _slice(pv, 64, pv.length - 64));
        sp1.approve(BATCH_VKEY, bad);
        r0.approve(BATCH_IMAGE, bad);
        vm.expectRevert(NiuMetaBatchAtm.BA_BadPvVersion.selector);
        atm.submitBatch("ok", R0OK, bad, cur[0]);
    }

    /// @dev C-8 P-1..P-10 parameters (user ruling 2026-11-09) construct, and the G-7 per-leaf bound
    ///      follows hourlyCapOf(d − 1).
    function test_g7_c8Parameters_andLeafCap() public {
        NiuMetaBatchAtm.Params memory p = _params();
        p.claimDelay = 1 hours;
        p.anchorDelay = 6 hours;
        p.largeThreshold = 10_000e6;
        p.largeClaimDelay = 24 hours;
        p.dailyCapInitial = 100_000e6;
        p.dailyCapStep = 5_000e6;
        p.dailyCapFinal = 1_000_000e6;
        p.hourlyCapInitial = 20_000e6;
        p.hourlyCapStep = 1_000e6;
        p.hourlyCapFinal = 200_000e6;
        p.tvlCapBps = 1250;
        p.minWithdrawal = 10e6;
        p.d13SlopeBps = 10_000;
        p.unbondingSafetyMargin = 1 days;
        p.priorityWindow = 1 hours;
        _redeployAtm(p);
        uint256 t0 = atm.deployedAt();
        assertEq(_leafCap(atm, t0), 20_000e6);
        assertEq(_leafCap(atm, t0 + 1 days), 20_000e6, "day 1 => d - 1 = 0");
        assertEq(_leafCap(atm, t0 + 2 days), 21_000e6);
        assertEq(_leafCap(atm, t0 + 400 days), 200_000e6);
        assertEq(_leafCap(atm, t0 - 1), 20_000e6, "clock skew before deployment");
        assertEq(atm.maxAnchorAge(), 14 days - 1 days - 6 hours);
    }

    function _slice(bytes memory b, uint256 from, uint256 len) internal pure returns (bytes memory r) {
        r = new bytes(len);
        for (uint256 i = 0; i < len; i++) {
            r[i] = b[from + i];
        }
    }

    /// @dev P3-A §10.8 per-leaf bound (guest side), mirrored for tests.
    function _leafCap(NiuMetaBatchAtm a, uint256 niuTime) internal view returns (uint256) {
        uint256 d = niuTime >= a.deployedAt() ? (niuTime - a.deployedAt()) / 1 days : 0;
        return lens.hourlyCapOf(a, d == 0 ? 0 : d - 1);
    }
}
