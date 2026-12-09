// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {NiuMetaBatchAtmPv} from "../../src/Ethereum/NiuMetaBatchAtmPv.sol";

// Independent security review of the 4th fix batch (547082703, 2026-11-09, T3). PoCs for NEW issues,
// turned into regression tests by fix batch 5.
// Run: forge test --match-path 'test/review/ReviewFix4.t.sol' --out out-review --cache-path cache-review

import {NiuMetaBatchAtm} from "../../src/Ethereum/NiuMetaBatchAtm.sol";
import {NiuMetaL1Vault} from "../../src/Ethereum/NiuMetaL1Vault.sol";
import {BatchAtmBase} from "../Ethereum/BatchAtmBase.sol";
import {L1VaultBase} from "../Ethereum/L1VaultBase.sol";
import {L1VaultMockVerifier} from "../Ethereum/L1VaultMocks.sol";

contract ReviewFix4AtmTest is BatchAtmBase {
    /// @dev U-7 same-committee refresh of shard 0 (keeps the frozen shard's anchor young).
    function _refresh(uint64 e) internal {
        NiuMetaBatchAtm.Endpoint memory g = eps[0][1];
        eps[0][e] = NiuMetaBatchAtm.Endpoint(e, g.committeeRoot, g.pkRoot, e * 1000, uint64(_now()));
        _keepAlive1(0, e);
    }

    /// @notice N-M1 regression: a voided batch whose leaves nobody can open no longer freezes the
    ///         shard forever. Before `status_time + 30 d + 15 min` unfreeze still needs sealing; after
    ///         it governance may unfreeze, and those leaves are unclaimable on any atm (claimNotAfter).
    function test_regress_NM1_unsealableVoid_unfreezeAfterExpiry_leavesDeadEverywhere() public {
        // the leaves exist (we keep them to prove unclaimability later) but are never published
        NiuMetaBatchAtm.Leaf[] memory ls = _leaves(3, 100e6, 0, 9);
        (bytes32 root, bytes32[][] memory pr) = _tree(0, 1, ls);
        pvStatusTime = uint64(_now());
        bytes memory pv = _pv(PvIn(0, 1, _effNow(0), _ep(0, 1), root, 3, 300e6, address(0)));
        sp1.approve(BATCH_VKEY, pv);
        r0.approve(BATCH_IMAGE, pv);
        vm.recordLogs();
        atm.submitBatch("ok", R0OK, pv, cur[0]);
        _absorb(vm.getRecordedLogs());
        NiuMetaBatchAtm.BatchMeta memory m = lastMeta;
        uint256 statusTime = m.statusTime;
        _guard(_intent(uint8(3), 0, lens.batchMetaHash(atm, m), m.batchSeq, keccak256("void-forged")), m);
        assertEq(atm.voidExpiry(0), statusTime + 30 days + 15 minutes);

        // keep the frozen shard's anchor young (U-7 same-committee refresh)
        vm.warp(statusTime + 10 days);
        _refresh(2);
        vm.warp(statusTime + 20 days);
        _refresh(3);
        // before expiry: sealing still required
        vm.warp(statusTime + 30 days + 15 minutes);
        vm.prank(address(gov));
        vm.expectRevert(NiuMetaBatchAtm.BA_VoidNotSealed.selector);
        atm.unfreeze(0);
        // after expiry: unfreeze without sealing
        vm.warp(statusTime + 30 days + 15 minutes + 1);
        vm.prank(address(gov));
        atm.unfreeze(0);
        assertFalse(atm.isFrozen(0));

        // the same leaves re-proved under a new batch_seq are dead: claim reverts, claimMany skips
        pvStatusTime = 0;
        (NiuMetaBatchAtm.BatchMeta memory m2, bytes32[][] memory pr2) = _submit(0, 2, 3, ls, address(0));
        vm.warp(_now() + 1 hours);
        vm.expectRevert(NiuMetaBatchAtm.BA_LeafExpired.selector);
        atm.claim(m2, ls[0], 0, pr2[0]);
        uint256[] memory fees = new uint256[](3);
        assertEq(atm.claimMany(m2, ls, fees, _flat(pr2, 0, 3)), 0);
        // … and on a fresh (D-19 replacement) atm against the same vault
        NiuMetaBatchAtm.Params memory p = _params();
        _redeployAtm(p);
        (NiuMetaBatchAtm.BatchMeta memory m3, bytes32[][] memory pr3) = _submit(0, 7, 1, ls, address(0));
        vm.warp(_now() + 1 hours);
        vm.expectRevert(NiuMetaBatchAtm.BA_LeafExpired.selector);
        atm.claim(m3, ls[1], 0, pr3[1]);
        // a leaf whose deadline lies beyond its proof's status_time + 30 d is refused outright
        NiuMetaBatchAtm.Leaf[] memory far = _leaves(1, 100e6, 0, 10);
        far[0].claimNotAfter = uint64(_now() + 31 days);
        (NiuMetaBatchAtm.BatchMeta memory m4, bytes32[][] memory pr4) = _submit(0, 8, 1, far, address(0));
        vm.warp(_now() + 1 hours);
        vm.expectRevert(NiuMetaBatchAtm.BA_LeafExpired.selector);
        atm.claim(m4, far[0], 0, pr4[0]);
        pr;
    }

    /// @notice N-M1: a later void after an earlier one expired only counts its own leaves.
    function test_regress_NM1_expiredVoidDroppedIndividually() public {
        NiuMetaBatchAtm.Leaf[] memory a = _leaves(4, 10e6, 0, 11);
        (NiuMetaBatchAtm.BatchMeta memory ma,) = _submit(0, 1, 1, a, address(0));
        _guard(_intent(uint8(3), 0, lens.batchMetaHash(atm, ma), 1, keccak256("v-a")), ma);
        assertEq(atm.voidUnsealed(0), 4);
        uint256 t0 = _now();
        vm.warp(t0 + 10 days);
        _refresh(2);
        vm.warp(t0 + 20 days);
        _refresh(3);
        vm.warp(t0 + 31 days);
        vm.prank(address(gov));
        atm.unfreeze(0);
        NiuMetaBatchAtm.Leaf[] memory b = _leaves(2, 10e6, 0, 12);
        (NiuMetaBatchAtm.BatchMeta memory mb, bytes32[][] memory pb) = _submit(0, 2, 3, b, address(0));
        _guard(_intent(uint8(3), 0, lens.batchMetaHash(atm, mb), 2, keccak256("v-b")), mb);
        assertEq(atm.voidUnsealed(0), 6, "F5-M1: per-batch counts, no shard-level reset");
        atm.sealVoidedLeaves(mb, b, _flat(pb, 0, 2));
        vm.prank(address(gov));
        vm.expectRevert(NiuMetaBatchAtm.BA_VoidNotSealed.selector);
        atm.unfreeze(0); // A's (expired) count still present until dropped
        NiuMetaBatchAtm.Leaf[] memory none = new NiuMetaBatchAtm.Leaf[](0);
        atm.sealVoidedLeaves(ma, none, new bytes32[](0)); // drop expired A
        assertEq(atm.voidUnsealed(0), 0);
        vm.prank(address(gov));
        atm.unfreeze(0); // sealed / dropped ⇒ no need to wait
    }

    /// @notice N-M2 regression: sealing never marks an id that was already paid (via another batch).
    function test_regress_NM2_sealSkipsPaidLeaf() public {
        NiuMetaBatchAtm.Leaf[] memory ls = _leaves(2, 100e6, 0, 5);
        (NiuMetaBatchAtm.BatchMeta memory m1, bytes32[][] memory pr1) = _submit(0, 1, 1, ls, address(0));
        (NiuMetaBatchAtm.BatchMeta memory m2, bytes32[][] memory pr2) = _submit(0, 2, 1, ls, address(0));
        vm.warp(_now() + 1 hours);
        atm.claim(m2, ls[0], 0, pr2[0]);
        bytes32 c = lens.batchMetaHash(atm, m1);
        _guard(_intent(uint8(3), 0, c, m1.batchSeq, keccak256("void-1")), m1);
        atm.sealVoidedLeaves(m1, ls, _flat(pr1, 0, 2));
        assertEq(atm.voidUnsealed(0), 0);
        assertTrue(vault.withdrawalPaid(ls[0].withdrawalId));
        assertFalse(vault.withdrawalVoided(ls[0].withdrawalId), "paid id never marked voided");
        assertTrue(vault.withdrawalVoided(ls[1].withdrawalId));
    }

    /// @notice R-L3 residual regression: the previous committee keeps its rights for PREV_GRACE (1 h)
    ///         beyond the horizon, i.e. ≥ 1 h after its successor matured even in the D-13 extreme region.
    function test_regress_RL3_previousGraceHour() public {
        NiuMetaBatchAtm.Endpoint memory e1 = eps[0][1];
        vm.warp(_now() + atm.maxAnchorAge() - 1 hours);
        _keepAlive1(0, 2);
        uint64 readyAt = curV[0].pendReadyAt;
        vm.warp(uint256(readyAt));
        kaSealed = 1;
        _keepAlive1(0, 2); // promotes
        uint256 horizonEnd = uint256(curV[0].prevTime) + atm.maxAnchorAge() + atm.anchorDelay();
        assertEq(uint256(readyAt), horizonEnd, "extreme case: matured exactly at the horizon");
        vm.warp(horizonEnd + 1 hours);
        assertEq(atm.committeeRole(0, cur[0], e1), uint8(2), "still PREVIOUS 1 h after maturity");
        vm.warp(horizonEnd + 1 hours + 1);
        assertEq(atm.committeeRole(0, cur[0], e1), uint8(0));
    }
}

contract ReviewFix4VaultTest is L1VaultBase {
    /// @notice N-M3 regression: a new direct-verifier release (different code, still stateless) is
    ///         installable through D-19.
    function test_regress_NM3_newVerifierVersion_installable() public {
        L1VaultMockVerifier v3 = new L1VaultMockVerifier(3);
        NewSp1Atm a = new NewSp1Atm(address(vault), address(v3));
        vm.prank(address(gov));
        vault.proposeAtm(address(a));
        vm.warp(block.timestamp + 3 days);
        vault.executeAtm();
        assertEq(vault.atm(), address(a));
    }
}

contract NewSp1Atm {
    address public vault;
    address public sp1Verifier;
    address public riscZeroVerifier;
    bytes32 public constant batchProgramVKey = keccak256("b");
    bytes32 public constant keepAliveProgramVKey = keccak256("k");
    bytes32 public constant batchImageId = keccak256("bi");
    bytes32 public constant keepAliveImageId = keccak256("ki");
    bytes32 public constant genesisAnchorsDigest = keccak256("g");
    /// @dev code-size split: real stateless decoder (vault scans + pins it)
    address public immutable pvCodec = address(new NiuMetaBatchAtmPv(1, 1, 1, 1));

    constructor(address v, address sp1) {
        vault = v;
        sp1Verifier = sp1;
        riscZeroVerifier = address(new L1VaultMockVerifier(2));
    }

    function guardAuthority() external view returns (address) {
        return address(NiuMetaL1Vault(vault).pauseAuthority());
    }

    function governance() external view returns (address) {
        return NiuMetaL1Vault(vault).governance();
    }
}
