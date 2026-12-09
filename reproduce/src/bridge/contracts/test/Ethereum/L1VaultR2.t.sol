// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;
import {MIN_DEPOSIT_USDC6} from "./L1VaultMocks.sol";

import {NiuMetaL1Vault} from "../../src/Ethereum/NiuMetaL1Vault.sol";
import {IL1VaultPayout} from "../../src/Ethereum/IL1VaultPayout.sol";
import {L1VaultBase} from "./L1VaultBase.sol";
import {L1VaultMockAtm, L1VaultMockAtm2} from "./L1VaultMocks.sol";

/// @notice Vault side of design §15 R2-c, P4-B G-2 (U-6) and U-9.
contract L1VaultR2Test is L1VaultBase {
    address internal rcpt = address(0xC0FFEE);

    function _dep(uint256 amount) internal {
        vm.prank(user);
        vault.deposit(amount, PRINCIPAL);
    }

    // ── R2-c checkInvariant ──────────────────────────────────────────────────

    function test_r2c_checkInvariant_noopWhenSolvent_andDonationCannotTrip() public {
        _dep(1_000e6);
        assertFalse(vault.checkInvariant());
        // a donation only increases the balance: shortfall stays 0
        usdc.mint(address(vault), 5e6);
        assertFalse(vault.checkInvariant());
        assertFalse(vault.paused());
        // through normal payouts the shortfall never moves
        _installAtm(address(atm));
        atm.pay(rcpt, 400e6);
        assertFalse(vault.checkInvariant());
        (uint256 bal, uint256 out, uint256 sf) = vault.solvency();
        assertEq(bal, 605e6);
        assertEq(out, 600e6);
        assertEq(sf, 0);
    }

    function test_r2c_realShortfall_trips_payoutReverts_ackPreventsGriefing() public {
        _dep(1_000e6);
        _installAtm(address(atm));
        // external loss (e.g. Circle seizure): vault balance drops by 100
        deal(address(usdc), address(vault), 900e6);
        // payout self-check refuses to pay while the new shortfall is unacknowledged
        vm.expectRevert(NiuMetaL1Vault.L1V_InvariantViolated.selector);
        atm.pay(rcpt, 1e6);
        // anyone trips the pause; it does not invalidate proposals (generation unchanged)
        uint64 g = vault.pauseGeneration();
        vm.prank(address(0xBAD));
        assertTrue(vault.checkInvariant());
        assertTrue(vault.paused());
        assertEq(vault.pauseGeneration(), g);
        // calling again while paused is a no-op
        assertFalse(vault.checkInvariant());
        // governance unpauses (C-3: no invariant check), acknowledging the 100 shortfall
        vm.prank(address(gov));
        vault.unpause();
        assertEq(vault.shortfallAck(), 100e6);
        // griefing: the SAME shortfall can never re-pause the vault
        vm.prank(address(0xBAD));
        assertFalse(vault.checkInvariant());
        assertFalse(vault.paused());
        // payouts continue (shortfall stays 100 through payouts)
        atm.pay(rcpt, 50e6);
        assertFalse(vault.checkInvariant());
        // a FURTHER loss trips again
        deal(address(usdc), address(vault), usdc.balanceOf(address(vault)) - 1);
        assertTrue(vault.checkInvariant());
    }

    function test_r2c_payoutMany_selfCheck() public {
        _dep(1_000e6);
        _installAtm(address(atm));
        deal(address(usdc), address(vault), 999e6);
        bytes32[] memory ids = new bytes32[](1);
        address[] memory tos = new address[](1);
        uint256[] memory a = new uint256[](1);
        ids[0] = keccak256("m1");
        tos[0] = rcpt;
        a[0] = 1e6;
        vm.expectRevert(NiuMetaL1Vault.L1V_InvariantViolated.selector);
        atm.payMany(ids, tos, a, address(0), 0);
    }

    // ── G-2 rolling budget ───────────────────────────────────────────────────

    function _smallBudgetVault() internal returns (NiuMetaL1Vault v, L1VaultMockAtm a) {
        // daily curve 100 (+10/day, ≤ 200) ⇒ curve part of the capacity 200
        v = new NiuMetaL1Vault(
            address(usdc), address(gov), address(auth), address(0), NiuMetaL1Vault.BudgetParams(100e6, 10e6, 200e6), MIN_DEPOSIT_USDC6
        );
        a = new L1VaultMockAtm(IL1VaultPayout(address(v)));
        vm.prank(address(gov));
        v.proposeAtm(address(a));
        vm.warp(block.timestamp + 3 days);
        v.executeAtm();
        vm.prank(user);
        usdc.approve(address(v), type(uint256).max);
    }

    function test_g2_budget_capsBurst_andRefillsAtHalfRate() public {
        (NiuMetaL1Vault v, L1VaultMockAtm a) = _smallBudgetVault();
        vm.prank(user);
        v.deposit(400e6, PRINCIPAL); // 25 % TVL = 100 < curve part
        // day 3 ⇒ curve 130, capacity 260
        assertEq(v.budgetCapacity(), 260e6);
        a.pay(rcpt, 200e6);
        a.pay(rcpt, 60e6);
        vm.expectRevert(NiuMetaL1Vault.L1V_BudgetExceeded.selector);
        a.pay(rcpt, 1e6);
        // refill at capacity / 2 per day: 12 h ⇒ +65
        vm.warp(block.timestamp + 12 hours);
        a.pay(rcpt, 65e6);
        vm.expectRevert(NiuMetaL1Vault.L1V_BudgetExceeded.selector);
        a.pay(rcpt, 1e6);
    }

    function test_g2_budget_tvlBranch() public {
        (NiuMetaL1Vault v, L1VaultMockAtm a) = _smallBudgetVault();
        vm.prank(user);
        v.deposit(4_000e6, PRINCIPAL);
        assertEq(v.budgetCapacity(), 1_000e6, "25 % of outstanding > 2 x curve");
        a.pay(rcpt, 1_000e6);
        vm.expectRevert(NiuMetaL1Vault.L1V_BudgetExceeded.selector);
        a.pay(rcpt, 1e6);
    }

    function test_g2_budget_payoutManySum() public {
        (NiuMetaL1Vault v, L1VaultMockAtm a) = _smallBudgetVault();
        vm.prank(user);
        v.deposit(400e6, PRINCIPAL);
        bytes32[] memory ids = new bytes32[](2);
        address[] memory tos = new address[](2);
        uint256[] memory amts = new uint256[](2);
        ids[0] = keccak256("b1");
        ids[1] = keccak256("b2");
        tos[0] = rcpt;
        tos[1] = rcpt;
        amts[0] = 130e6;
        amts[1] = 130e6;
        vm.expectRevert(NiuMetaL1Vault.L1V_BudgetExceeded.selector);
        a.payMany(ids, tos, amts, address(0xFEE), 1e6); // 261 > 260 (fee counts)
        a.payMany(ids, tos, amts, address(0), 0); // exactly 260
        assertEq(v.budgetAvailable(), 0);
    }

    function test_g2_badBudgetParams() public {
        vm.expectRevert(NiuMetaL1Vault.L1V_BadBudget.selector);
        new NiuMetaL1Vault(address(usdc), address(gov), address(auth), address(0), NiuMetaL1Vault.BudgetParams(0, 0, 1), MIN_DEPOSIT_USDC6);
        vm.expectRevert(NiuMetaL1Vault.L1V_BadBudget.selector);
        new NiuMetaL1Vault(address(usdc), address(gov), address(auth), address(0), NiuMetaL1Vault.BudgetParams(2, 0, 1), MIN_DEPOSIT_USDC6);
        vm.expectRevert(NiuMetaL1Vault.L1V_BadBudget.selector);
        new NiuMetaL1Vault(address(usdc), address(gov), address(auth), address(0), NiuMetaL1Vault.BudgetParams(1, 3, 2), MIN_DEPOSIT_USDC6);
    }

    // ── U-9 repeat voiding needs 66/129 ──────────────────────────────────────

    function _thresholdPause(bytes32 alertId, uint256 reported) internal {
        auth.setReportedSigners(reported);
        NiuMetaL1Vault.PauseIntent memory it = _intent(alertId);
        (bytes memory cs,) = _pauseSigs(it, 0x07);
        vault.pauseWithThreshold(it, cs);
    }

    /// @dev Renamed 2026-11-10 from `test_u9_secondVoidOfSameProposalNeeds66` (U-9 escalating void threshold, implemented as R-H1).
    function test_rH1_secondVoidOfSameConfigNeeds66() public {
        _installAtm(address(atm));
        L1VaultMockAtm2 next = new L1VaultMockAtm2(IL1VaultPayout(address(vault)));
        bytes32 h = vault.atmConfigHash(address(next));
        vm.prank(address(gov));
        vault.proposeAtm(address(next));
        // first void with 44 works
        _thresholdPause("u9-1", 44);
        assertEq(vault.atmVoidCount(h), 1);
        assertTrue(vault.pendingAtmGeneration() != vault.pauseGeneration(), "invalidated");
        vm.prank(address(gov));
        vault.unpause();
        // same proposal again
        vm.prank(address(gov));
        vault.proposeAtm(address(next));
        // 65 signers: pauses, but the proposal survives
        _thresholdPause("u9-2", 65);
        assertTrue(vault.paused());
        assertEq(vault.pendingAtmGeneration(), vault.pauseGeneration(), "kept");
        assertEq(vault.atmVoidCount(h), 1);
        vm.warp(block.timestamp + 3 days);
        vault.executeAtm(); // executes even though paused (vault stays paused)
        assertEq(vault.atm(), address(next));
    }

    /// @dev Renamed 2026-11-10 from `test_u9_66InvalidatesAgain_andOtherProposalCountsFresh` (U-9 escalating void threshold, implemented as R-H1).
    function test_rH1_66InvalidatesAgain_andOtherConfigCountsFresh() public {
        _installAtm(address(atm));
        L1VaultMockAtm2 next = new L1VaultMockAtm2(IL1VaultPayout(address(vault)));
        bytes32 h = vault.atmConfigHash(address(next));
        vm.prank(address(gov));
        vault.proposeAtm(address(next));
        _thresholdPause("u9-a", 44);
        vm.prank(address(gov));
        vault.unpause();
        vm.prank(address(gov));
        vault.proposeAtm(address(next));
        _thresholdPause("u9-b", 66);
        assertEq(vault.atmVoidCount(h), 2);
        vm.warp(block.timestamp + 3 days);
        vm.expectRevert(NiuMetaL1Vault.L1V_ProposalInvalidatedByPause.selector);
        vault.executeAtm();
        // a different proposal (other config hash) starts at zero: 44 voids it
        vm.prank(address(gov));
        vault.unpause();
        L1VaultMockAtm other = new L1VaultMockAtm(IL1VaultPayout(address(vault)));
        vm.prank(address(gov));
        vault.proposeAtm(address(other));
        _thresholdPause("u9-c", 44);
        assertTrue(vault.pendingAtmGeneration() != vault.pauseGeneration());
        // governance pause always invalidates
        vm.prank(address(gov));
        vault.unpause();
        vm.prank(address(gov));
        vault.proposeAtm(address(next));
        vm.prank(address(gov));
        vault.pause();
        assertTrue(vault.pendingAtmGeneration() != vault.pauseGeneration());
    }

    /// @dev Storage layout of the appended slots (P2 NiuMeta side reads slots 1, 2, 8 by proof).
    function test_layout_appendedSlots() public {
        _dep(1_000e6);
        _installAtm(address(atm));
        atm.payId(keccak256("id-x"), rcpt, 10e6);
        assertEq(uint256(vm.load(address(vault), keccak256(abi.encode(keccak256("id-x"), uint256(8))))), 1);
        uint256 s9 = uint256(vm.load(address(vault), bytes32(uint256(9))));
        assertEq(s9 & type(uint128).max, vault.budgetUsed());
        assertEq(s9 >> 128, vault.budgetTime());
        assertEq(uint256(vm.load(address(vault), bytes32(uint256(2)))), 10e6, "totalPaidOut stays slot 2");
    }

    /// @dev R2-a moved into the vault (3rd-batch ruling): per-shard gross paid is global over atms, so a
    ///      D-19 replacement atm cannot pay beyond S − X after the old atm paid X.
    function test_r2a_paidByShard_survivesAtmSwap() public {
        _dep(1_000e6);
        _installAtm(address(atm));
        uint256 S = 500e6;
        atm.payShard(keccak256("s-1"), rcpt, 300e6, 3, S); // X = 300
        assertEq(vault.paidByShard(3), 300e6);
        L1VaultMockAtm2 next = new L1VaultMockAtm2(IL1VaultPayout(address(vault)));
        _installAtm(address(next));
        vm.expectRevert(NiuMetaL1Vault.L1V_SealedTotalExceeded.selector);
        next.payShard(keccak256("s-2"), rcpt, 200e6 + 1, 3, S);
        next.payShard(keccak256("s-2"), rcpt, 200e6, 3, S); // exactly S − X
        assertEq(vault.paidByShard(3), S);
        // other shards are independent
        next.payShard(keccak256("s-3"), rcpt, 10e6, 4, 10e6);
        // payoutMany books the merged fee too
        bytes32[] memory ids = new bytes32[](1);
        address[] memory tos = new address[](1);
        uint256[] memory a = new uint256[](1);
        ids[0] = keccak256("s-4");
        tos[0] = rcpt;
        a[0] = 1e6;
        vm.expectRevert(NiuMetaL1Vault.L1V_SealedTotalExceeded.selector);
        vm.prank(address(next));
        vault.payoutMany(ids, tos, a, address(0xFEE), 1, 4, 11e6);
        assertEq(uint256(vm.load(address(vault), keccak256(abi.encode(uint256(3), uint256(12))))), S, "slot 12");
    }
}
