// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {NiuMetaBatchAtm} from "../../src/Ethereum/NiuMetaBatchAtm.sol";
import {BatchAtmBase} from "./BatchAtmBase.sol";

/// @notice P1 contract ruling list (2026-11-09) items implemented in the atm:
///         C-5 shard activation, C-7 TVL-ratio cap, C-12 hand-off span, C-13 skip paid-elsewhere,
///         C-14 void matured-unpromoted pending, C-15 packed anchor state, C-1 committee view.
contract BatchAtmC1Test is BatchAtmBase {
    NiuMetaBatchAtm.BatchMeta internal noMeta;
    NiuMetaBatchAtm.AnchorState internal empty;

    bytes32 internal constant ACT_TAG = keccak256("NiuMeta_EthShardActivate_v2");

    /// @dev Activation pv v2 (P3-A §10.5, 14 words).
    function _actRaw(uint16 sponsor, bytes32 sponsorPrev, uint16 shard, NiuMetaBatchAtm.Endpoint memory e)
        internal
        view
        returns (bytes memory)
    {
        return abi.encode(
            ACT_TAG, uint256(0x0303), block.chainid, NET, address(atm), sponsor, sponsorPrev, uint256(1000), shard,
            e.epoch, e.committeeRoot, e.pkRoot, e.startHeight, e.startTime
        );
    }

    // ── C-5 activation helpers ───────────────────────────────────────────────

    function _actPv(uint16 sponsor, uint16 shard, NiuMetaBatchAtm.Endpoint memory e) internal returns (bytes memory pv) {
        pv = _actRaw(sponsor, _effNow(sponsor), shard, e);
        sp1.approve(KA_VKEY, pv);
        r0.approve(KA_IMAGE, pv);
    }

    function _activate(uint16 sponsor, uint16 shard, uint64 epoch) internal {
        bytes memory pv = _actPv(sponsor, shard, _ep(shard, epoch));
        vm.recordLogs();
        atm.activateShard("ok", R0OK, pv, cur[sponsor], cur[shard]);
        _absorb(vm.getRecordedLogs());
    }

    function test_c5_activation_pendingThenUsable() public {
        assertEq(atm.anchorHash(5), bytes32(0));
        _activate(0, 5, 1);
        assertEq(curV[5].effCommit, bytes32(0), "starts as pending only");
        assertEq(curV[5].pendCommit, lens.anchorCommitOf(atm, 5, _ep(5, 1)));
        assertEq(curV[5].seq, 1);
        assertEq(curV[5].pendReadyAt, _now() + 6 hours, "sponsor age 0 => base anchor delay (G-3prime)");
        // not usable before maturity
        NiuMetaBatchAtm.Leaf[] memory ls = _leaves(1, 1e6, 0, 501);
        (bytes32 root,) = _tree(5, 1, ls);
        bytes memory pv = _pv(PvIn(5, 1, bytes32(0), _ep(5, 1), root, 1, 1e6, address(0)));
        sp1.approve(BATCH_VKEY, pv);
        r0.approve(BATCH_IMAGE, pv);
        vm.expectRevert(NiuMetaBatchAtm.BA_ShardNotInitialised.selector);
        atm.submitBatch("ok", R0OK, pv, cur[5]);
        // after maturity: lazy promotion, normal batch from the activated committee
        vm.warp(_now() + 6 hours);
        (NiuMetaBatchAtm.BatchMeta memory m, bytes32[][] memory pr) = _submit(5, 1, 1, ls, address(0));
        assertEq(curV[5].effCommit, lens.anchorCommitOf(atm, 5, _ep(5, 1)));
        vm.warp(_now() + 1 hours);
        atm.claim(m, ls[0], 0, pr[0]);
        assertEq(usdc.balanceOf(ls[0].recipient), 1e6);
        // a second activation of an initialised shard is rejected
        bytes memory again = _actPv(0, 5, _ep(5, 2));
        vm.expectRevert(NiuMetaBatchAtm.BA_ShardAlreadyInitialised.selector);
        atm.activateShard("ok", R0OK, again, cur[0], cur[5]);
    }

    function test_c5_activation_rejects() public {
        NiuMetaBatchAtm.Endpoint memory e = _ep(6, 1);
        // self-sponsor
        bytes memory pv = _actRaw(uint16(0), _effNow(0), uint16(0), e);
        sp1.approve(KA_VKEY, pv);
        r0.approve(KA_IMAGE, pv);
        vm.expectRevert(NiuMetaBatchAtm.BA_SelfSponsor.selector);
        atm.activateShard("ok", R0OK, pv, cur[0], empty);
        // uninitialised sponsor
        pv = _actRaw(uint16(7), bytes32(0), uint16(6), e);
        vm.expectRevert(NiuMetaBatchAtm.BA_ShardNotInitialised.selector);
        atm.activateShard("ok", R0OK, pv, empty, empty);
        // sponsor base must be the sponsor's effective anchor
        pv = _actRaw(uint16(0), keccak256("x"), uint16(6), e);
        vm.expectRevert(NiuMetaBatchAtm.BA_PrevAnchorMismatch.selector);
        atm.activateShard("ok", R0OK, pv, cur[0], empty);
        // shard out of range
        pv = _actRaw(uint16(0), _effNow(0), uint16(40), e);
        vm.expectRevert(NiuMetaBatchAtm.BA_ShardOutOfRange.selector);
        atm.activateShard("ok", R0OK, pv, cur[0], empty);
        // wrong tag (a keep-alive-tagged pv) / wrong length
        pv = _actPv(0, 6, e);
        bytes memory bad = bytes.concat(keccak256("NiuMeta_EthAnchorKeepAlive_v3"), _tail(pv, 32));
        vm.expectRevert(NiuMetaBatchAtm.BA_BadPvTag.selector);
        atm.activateShard("ok", R0OK, bad, cur[0], empty);
        vm.expectRevert(NiuMetaBatchAtm.BA_BadPvLength.selector);
        atm.activateShard("ok", R0OK, bytes.concat(pv, bytes32(0)), cur[0], empty);
        // both proofs required (D-26)
        r0.setRejectAll(true);
        vm.expectRevert();
        atm.activateShard("ok", R0OK, pv, cur[0], empty);
        r0.setRejectAll(false);
        vm.expectRevert();
        atm.activateShard("bad", R0OK, pv, cur[0], empty);
        // frozen target shard
        _guard(_intent(1, 6, 0, 0, keccak256("freeze-6")), noMeta);
        vm.expectRevert(NiuMetaBatchAtm.BA_ShardFrozen.selector);
        atm.activateShard("ok", R0OK, pv, cur[0], empty);
    }

    /// @dev A voided activation leaves the shard without anchor; a later honest activation works and
    ///      gets a fresh transition id (the voided one stays voided).
    function test_c5_voidedActivation_reactivates() public {
        _activate(0, 8, 1);
        _guard(_intent(2, 8, curV[8].pendCommit, curV[8].seq, keccak256("void-act")), noMeta);
        assertEq(curV[8].pendCommit, bytes32(0));
        assertEq(curV[8].effCommit, bytes32(0));
        assertTrue(atm.voidedTransition(lens.batchKey(atm, 8, 1)));
        vm.prank(address(gov));
        atm.unfreeze(8);
        _activate(0, 8, 2);
        assertEq(curV[8].seq, 2, "new transition id");
        vm.warp(_now() + 6 hours);
        _keepAlive1(8, 3); // promoted, usable
        assertEq(curV[8].effEpoch, 2);
    }

    // ── C-12 hand-off span ───────────────────────────────────────────────────

    function test_c12_spanTooLong_rejected() public {
        uint64 h0 = _ep(0, 1).startHeight; // 1000
        NiuMetaBatchAtm.Endpoint storage far = eps[0][2];
        far.epoch = 2;
        far.committeeRoot = keccak256("far");
        far.pkRoot = keccak256("farpk");
        far.startHeight = h0 + 201_601;
        far.startTime = uint64(_now());
        NiuMetaBatchAtm.Leaf[] memory ls = _leaves(1, 1e6, 0, 601);
        (bytes memory pv,) = _batchPv(0, 1, 2, ls, address(0));
        vm.expectRevert(NiuMetaBatchAtm.BA_HandoffSpanTooLong.selector);
        atm.submitBatch("ok", R0OK, pv, cur[0]);
        uint16[] memory s = new uint16[](1);
        uint64[] memory e = new uint64[](1);
        e[0] = 2;
        bytes memory ka = _kaPv(s, e);
        NiuMetaBatchAtm.AnchorState[] memory sts = _states(s);
        vm.expectRevert(NiuMetaBatchAtm.BA_HandoffSpanTooLong.selector);
        atm.keepAlive("ok", R0OK, ka, sts);
        // exactly 201 600 is allowed
        far.startHeight = h0 + 201_600;
        (pv,) = _batchPv(0, 1, 2, ls, address(0));
        atm.submitBatch("ok", R0OK, pv, cur[0]);
    }

    function test_c12_prevHeightAboveNew_rejected() public {
        prevHeightOverrideSet = true;
        prevHeightOverride = 5000; // > end.startHeight (2000)
        NiuMetaBatchAtm.Leaf[] memory ls = _leaves(1, 1e6, 0, 602);
        (bytes memory pv,) = _batchPv(0, 1, 2, ls, address(0));
        vm.expectRevert(NiuMetaBatchAtm.BA_HandoffSpanTooLong.selector);
        atm.submitBatch("ok", R0OK, pv, cur[0]);
        prevHeightOverrideSet = false;
    }

    // ── C-7 TVL-ratio daily cap ──────────────────────────────────────────────

    function test_c7_tvlCap_claimReverts_claimManySkips() public {
        // TVL 4 000 USDC × 12.5 % = 500 USDC/day (placeholder ratio), far below the curve cap
        vault.setOutstanding(4_000e6);
        assertEq(lens.tvlCapFor(atm, 0), 500e6);
        NiuMetaBatchAtm.Leaf[] memory ls = _leaves(3, 300e6, 0, 701);
        (NiuMetaBatchAtm.BatchMeta memory m, bytes32[][] memory pr) = _submit(0, 1, 1, ls, address(0));
        vm.warp(_now() + 1 hours);
        atm.claim(m, ls[0], 0, pr[0]);
        // TVL drops by the payout; cap base = outstanding + spentToday = 4000 (day-start TVL)
        vault.setOutstanding(3_700e6);
        assertEq(lens.tvlCapFor(atm, 300e6), 500e6);
        vm.expectRevert(NiuMetaBatchAtm.BA_TvlCapExceeded.selector);
        atm.claim(m, ls[1], 0, pr[1]);
        uint256[] memory fees = new uint256[](2);
        NiuMetaBatchAtm.Leaf[] memory two = new NiuMetaBatchAtm.Leaf[](2);
        two[0] = ls[1];
        two[1] = ls[2];
        bytes32[] memory fp = new bytes32[](2 * pr[1].length);
        for (uint256 i = 0; i < pr[1].length; i++) {
            fp[i] = pr[1][i];
            fp[pr[1].length + i] = pr[2][i];
        }
        assertEq(atm.claimMany(m, two, fees, fp), 0, "skipped by TVL cap");
        // next day: fresh window
        vm.warp(_now() + 1 days);
        assertEq(atm.claimMany(m, two, fees, fp), 1, "one fits 12.5% of 3700");
    }

    function test_c7_constructorBounds() public {
        NiuMetaBatchAtm.Params memory p = _params();
        uint16[] memory s = new uint16[](1);
        NiuMetaBatchAtm.Endpoint[] memory e = new NiuMetaBatchAtm.Endpoint[](1);
        e[0] = _ep(0, 1);
        p.tvlCapBps = 0;
        vm.expectRevert(NiuMetaBatchAtm.BA_BadConstructorArg.selector);
        new NiuMetaBatchAtm(p, s, e);
        p.tvlCapBps = 10_001;
        vm.expectRevert(NiuMetaBatchAtm.BA_BadConstructorArg.selector);
        new NiuMetaBatchAtm(p, s, e);
        p.tvlCapBps = 10_000;
        new NiuMetaBatchAtm(p, s, e);
        // C-11 / initial-atm wiring: the vault need not exist yet (address only)
        p.vault = address(0x1234);
        new NiuMetaBatchAtm(p, s, e);
        p.vault = address(0);
        vm.expectRevert(NiuMetaBatchAtm.BA_BadConstructorArg.selector);
        new NiuMetaBatchAtm(p, s, e);
    }

    // ── C-13 skip ids paid through another atm ───────────────────────────────

    function test_c13_claimMany_skipsPaidElsewhere() public {
        NiuMetaBatchAtm.Leaf[] memory ls = _leaves(3, 2e6, 0, 801);
        (NiuMetaBatchAtm.BatchMeta memory m, bytes32[][] memory pr) = _submit(0, 1, 1, ls, address(0));
        vm.warp(_now() + 1 hours);
        vault.markPaid(ls[1].withdrawalId); // paid via another atm
        uint256[] memory fees = new uint256[](3);
        assertEq(atm.claimMany(m, ls, fees, _flat(pr, 0, 3)), 2);
        assertEq(usdc.balanceOf(ls[0].recipient), 2e6);
        assertEq(usdc.balanceOf(ls[1].recipient), 0);
        assertEq(usdc.balanceOf(ls[2].recipient), 2e6);
        assertFalse(lens.isClaimed(atm, 0, 1, 1));
        assertEq(lens.spentToday(atm), 4e6, "skipped leaf consumes no cap");
        // single claim of a paid-elsewhere id still reverts in the vault
        vm.expectRevert(bytes("nullified"));
        atm.claim(m, ls[1], 0, pr[1]);
    }

    // ── C-14 void a matured but not yet promoted pending ─────────────────────

    function test_c14_voidMaturedUnpromotedPending() public {
        bytes32 genesis = curV[0].effCommit;
        _keepAlive1(0, 2);
        vm.warp(_now() + 7 hours); // matured, still unpromoted (promotion is lazy)
        assertGe(_now(), curV[0].pendReadyAt);
        _guard(_intent(2, 0, curV[0].pendCommit, curV[0].seq, keccak256("void-matured")), noMeta);
        assertEq(curV[0].pendCommit, bytes32(0));
        assertEq(curV[0].effCommit, genesis, "falls back to the older effective anchor");
    }

    // ── C-15 packed anchor state ─────────────────────────────────────────────

    function test_c15_packRoundTrip_andBounds() public view {
        NiuMetaBatchAtm.AnchorView memory v = NiuMetaBatchAtm.AnchorView({
            effCommit: keccak256("e"),
            effEpoch: uint64((1 << 48) - 1),
            effTime: uint64((1 << 40) - 1),
            pendCommit: keccak256("p"),
            pendEpoch: 7,
            pendTime: 8,
            pendReadyAt: 9,
            seq: uint64((1 << 40) - 1),
            prevCommit: keccak256("q"),
            prevEpoch: uint64((1 << 48) - 1),
            prevTime: uint64((1 << 40) - 1),
            prevSeq: uint64((1 << 40) - 2),
            effSeq: uint64((1 << 40) - 1)
        });
        NiuMetaBatchAtm.AnchorState memory s = codec.packAnchor(v);
        NiuMetaBatchAtm.AnchorView memory w = codec.unpackAnchor(s);
        assertEq(abi.encode(v), abi.encode(w));
        assertEq(abi.encode(s).length, 160, "5 words");
    }

    function test_c15_packOutOfRange_reverts() public {
        NiuMetaBatchAtm.AnchorView memory v;
        v.effEpoch = uint64(1 << 48);
        vm.expectRevert(NiuMetaBatchAtm.BA_BadEndpoint.selector);
        codec.packAnchor(v);
        v.effEpoch = 0;
        v.seq = uint64(1 << 40);
        vm.expectRevert(NiuMetaBatchAtm.BA_BadEndpoint.selector);
        codec.packAnchor(v);
    }

    function test_c15_epochAbove48bits_rejected() public {
        NiuMetaBatchAtm.Endpoint storage big = eps[0][2];
        big.epoch = uint64(1 << 48);
        big.committeeRoot = keccak256("big");
        big.pkRoot = keccak256("bigpk");
        big.startHeight = 2000;
        big.startTime = uint64(_now());
        uint16[] memory s = new uint16[](1);
        uint64[] memory e = new uint64[](1);
        e[0] = 2;
        bytes memory pv = _kaPv(s, e);
        NiuMetaBatchAtm.AnchorState[] memory sts = _states(s);
        vm.expectRevert(NiuMetaBatchAtm.BA_BadEndpoint.selector);
        atm.keepAlive("ok", R0OK, pv, sts);
    }

    // ── C-1 effective-committee view used by the pause authority ─────────────

    function test_c1_committeeRole() public {
        NiuMetaBatchAtm.Endpoint memory g = _ep(0, 1);
        assertEq(atm.committeeRole(0, cur[0], g), 1);
        assertEq(atm.committeeRole(0, cur[0], _ep(0, 2)), 0, "other endpoint");
        assertEq(atm.committeeRole(1, cur[0], g), 0, "other shard");
        assertEq(atm.committeeRole(40, cur[0], g), 0, "out of range");
        NiuMetaBatchAtm.AnchorState memory fake = cur[0];
        fake.meta ^= 1;
        assertEq(atm.committeeRole(0, fake, g), 0, "bad preimage");
        // a pending committee is never accepted, even after maturity, until promoted
        _keepAlive1(0, 2);
        assertEq(atm.committeeRole(0, cur[0], _ep(0, 2)), 0);
        vm.warp(_now() + 7 hours);
        assertEq(atm.committeeRole(0, cur[0], _ep(0, 2)), 0);
        assertEq(atm.committeeRole(0, cur[0], g), 1);
        // too old ⇒ not acceptable
        vm.warp(curV[0].effTime + atm.maxAnchorAge() + atm.anchorDelay() + 1 hours + 1); // R-L3 window + F5-L2 grace (matured pending present)
        assertEq(atm.committeeRole(0, cur[0], g), 0);
    }

    function _tail(bytes memory b, uint256 from) internal pure returns (bytes memory r) {
        r = new bytes(b.length - from);
        for (uint256 i = 0; i < r.length; i++) {
            r[i] = b[from + i];
        }
    }
}
