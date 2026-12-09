// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;
import {MIN_DEPOSIT_USDC6} from "./L1VaultMocks.sol";

import {Vm} from "forge-std/Test.sol";
import {L1VaultBase} from "./L1VaultBase.sol";
import {NiuMetaL1Vault} from "../../src/Ethereum/NiuMetaL1Vault.sol";
import {IL1VaultPayout} from "../../src/Ethereum/IL1VaultPayout.sol";
import {L1VaultMockAtm, L1VaultMockAtm2, L1VaultMockGovernance} from "./L1VaultMocks.sol";

contract L1VaultTest is L1VaultBase {
    // ── constructor ──────────────────────────────────────────────────────────
    function test_constructor_rejectsZeroAndEoa() public {
        vm.expectRevert(NiuMetaL1Vault.L1V_ZeroAddress.selector);
        new NiuMetaL1Vault(address(0), address(gov), address(auth), address(0), NiuMetaL1Vault.BudgetParams(1e27, 0, 1e27), MIN_DEPOSIT_USDC6);
        vm.expectRevert(NiuMetaL1Vault.L1V_NotContract.selector);
        new NiuMetaL1Vault(address(usdc), address(0xdead), address(auth), address(0), NiuMetaL1Vault.BudgetParams(1e27, 0, 1e27), MIN_DEPOSIT_USDC6);
        vm.expectRevert(NiuMetaL1Vault.L1V_NotContract.selector);
        new NiuMetaL1Vault(address(usdc), address(gov), address(0xdead), address(0), NiuMetaL1Vault.BudgetParams(1e27, 0, 1e27), MIN_DEPOSIT_USDC6);
    }

    // ── deposit ──────────────────────────────────────────────────────────────
    function test_deposit_basic() public {
        vm.prank(user);
        uint64 id = vault.deposit(100e6, PRINCIPAL);
        assertEq(id, 1);
        assertEq(vault.depositCount(), 1);
        assertEq(vault.totalDeposited(), 100e6);
        assertEq(usdc.balanceOf(address(vault)), 100e6);
        assertEq(vault.depositCommit(1), _commitOf(1, user, PRINCIPAL, 100e6, block.number));
        vm.prank(user);
        assertEq(vault.deposit(MIN_DEPOSIT_USDC6, PRINCIPAL), 2);
        assertEq(vault.totalDeposited(), 100e6 + MIN_DEPOSIT_USDC6);
    }

    function test_deposit_rejects() public {
        vm.startPrank(user);
        vm.expectRevert(NiuMetaL1Vault.L1V_BelowMinDeposit.selector);
        vault.deposit(0, PRINCIPAL);
        vm.expectRevert(NiuMetaL1Vault.L1V_ZeroPrincipal.selector);
        vault.deposit(MIN_DEPOSIT_USDC6, bytes32(0));
        vm.stopPrank();
    }

    /// @dev C-8 P-11 (user ruling 2026-11-10 #3; value 50 USDC per owner ruling 2026-11-24): constructor-immutable minimum on the NET amount.
    function test_deposit_minimum() public {
        assertEq(vault.minDeposit(), MIN_DEPOSIT_USDC6);
        assertEq(MIN_DEPOSIT_USDC6, 50_000_000, "C-8 P-11: 50 USDC");
        vm.startPrank(user);
        vm.expectRevert(NiuMetaL1Vault.L1V_BelowMinDeposit.selector);
        vault.deposit(MIN_DEPOSIT_USDC6 - 1, PRINCIPAL);
        assertEq(vault.depositCount(), 0);
        assertEq(vault.deposit(MIN_DEPOSIT_USDC6, PRINCIPAL), 1);
        vm.stopPrank();
        assertEq(vault.totalDeposited(), MIN_DEPOSIT_USDC6);
        // relayed: value − relayerFee must reach the minimum (value alone is not enough)
        Auth memory a = _signAuth(userPk, MIN_DEPOSIT_USDC6 + 500_000, PRINCIPAL, 1e6, bytes32("m1"));
        vm.prank(relayer);
        vm.expectRevert(NiuMetaL1Vault.L1V_BelowMinDeposit.selector);
        _submitAuth(a, 500_001);
        vm.prank(relayer);
        assertEq(_submitAuth(a, 500_000), 2, "net exactly at the minimum");
        assertEq(vault.totalDeposited(), 2 * MIN_DEPOSIT_USDC6);
        // zero minimum is refused at construction
        vm.expectRevert(NiuMetaL1Vault.L1V_BadMinDeposit.selector);
        new NiuMetaL1Vault(address(usdc), address(gov), address(auth), address(0), NiuMetaL1Vault.BudgetParams(1e27, 0, 1e27), 0);
    }

    function test_deposit_steadyState_gasProbe() public {
        vm.startPrank(user);
        vault.deposit(MIN_DEPOSIT_USDC6, PRINCIPAL);
        vault.deposit(MIN_DEPOSIT_USDC6 + 1e6, PRINCIPAL);
        vault.deposit(MIN_DEPOSIT_USDC6 + 2e6, PRINCIPAL);
        vm.stopPrank();
    }

    // ── EIP-3009 relayed deposit ─────────────────────────────────────────────
    function test_auth_deposit_netOfFee() public {
        Auth memory a = _signAuth(userPk, 60e6, PRINCIPAL, 2e6, bytes32("s1"));
        vm.prank(relayer);
        uint64 id = _submitAuth(a, 1_500_000);
        assertEq(id, 1);
        assertEq(usdc.balanceOf(relayer), 1_500_000);
        assertEq(usdc.balanceOf(address(vault)), 60e6 - 1_500_000);
        assertEq(vault.totalDeposited(), 60e6 - 1_500_000);
        assertEq(vault.depositCommit(1), _commitOf(1, user, PRINCIPAL, 60e6 - 1_500_000, block.number));
    }

    function test_auth_deposit_zeroFee() public {
        Auth memory a = _signAuth(userPk, MIN_DEPOSIT_USDC6, PRINCIPAL, 0, bytes32("s0"));
        vm.prank(relayer);
        _submitAuth(a, 0);
        assertEq(usdc.balanceOf(relayer), 0);
        assertEq(vault.totalDeposited(), MIN_DEPOSIT_USDC6);
    }

    function test_auth_nonceMatchesView() public view {
        assertEq(vault.depositAuthNonce(user, PRINCIPAL, 7, bytes32("x")), _authNonce(user, PRINCIPAL, 7, bytes32("x")));
    }

    function test_auth_tamperedPrincipal_fails() public {
        Auth memory a = _signAuth(userPk, 60e6, PRINCIPAL, 2e6, bytes32("s1"));
        a.principal = bytes32(uint256(0x666));
        vm.prank(relayer);
        vm.expectRevert(bytes("FiatTokenV2: invalid signature"));
        _submitAuth(a, 1e6);
    }

    function test_auth_tamperedMaxFee_fails() public {
        Auth memory a = _signAuth(userPk, 100e6, PRINCIPAL, 2e6, bytes32("s1"));
        a.maxFee = 40e6;
        vm.prank(relayer);
        vm.expectRevert(bytes("FiatTokenV2: invalid signature"));
        _submitAuth(a, 30e6);
    }

    function test_auth_tamperedSalt_fails() public {
        Auth memory a = _signAuth(userPk, 60e6, PRINCIPAL, 2e6, bytes32("s1"));
        a.salt = bytes32("s2");
        vm.prank(relayer);
        vm.expectRevert(bytes("FiatTokenV2: invalid signature"));
        _submitAuth(a, 1e6);
    }

    function test_auth_tamperedValue_fails() public {
        Auth memory a = _signAuth(userPk, 50e6, PRINCIPAL, 2e6, bytes32("s1"));
        a.value = 60e6;
        vm.prank(relayer);
        vm.expectRevert(bytes("FiatTokenV2: invalid signature"));
        _submitAuth(a, 1e6);
    }

    function test_auth_feeAboveMax_fails() public {
        Auth memory a = _signAuth(userPk, 50e6, PRINCIPAL, 2e6, bytes32("s1"));
        vm.prank(relayer);
        vm.expectRevert(NiuMetaL1Vault.L1V_FeeExceedsMax.selector);
        _submitAuth(a, 2e6 + 1);
    }

    function test_auth_valueNotAboveFee_fails() public {
        Auth memory a = _signAuth(userPk, 2e6, PRINCIPAL, 5e6, bytes32("s1"));
        vm.prank(relayer);
        vm.expectRevert(NiuMetaL1Vault.L1V_ValueNotAboveFee.selector);
        _submitAuth(a, 2e6);
    }

    function test_auth_replay_fails() public {
        Auth memory a = _signAuth(userPk, 60e6, PRINCIPAL, 2e6, bytes32("s1"));
        vm.prank(relayer);
        _submitAuth(a, 1e6);
        vm.prank(relayer);
        vm.expectRevert(bytes("FiatTokenV2: authorization is used or canceled"));
        _submitAuth(a, 1e6);
    }

    function test_auth_validityWindow() public {
        Auth memory a = _signAuth(userPk, 50e6, PRINCIPAL, 2e6, bytes32("w"));
        vm.warp(a.validBefore);
        vm.prank(relayer);
        vm.expectRevert(bytes("FiatTokenV2: authorization is expired"));
        _submitAuth(a, 0);

        vm.warp(1_800_000_000);
        Auth memory b = _signAuthWindow(userPk, 50e6, bytes32("w2"), block.timestamp + 100, block.timestamp + 1000);
        vm.prank(relayer);
        vm.expectRevert(bytes("FiatTokenV2: authorization is not yet valid"));
        _submitAuth(b, 0);
        vm.warp(block.timestamp + 101);
        vm.prank(relayer);
        _submitAuth(b, 0);
    }

    function test_auth_callerMustBePayee_directCallFails() public {
        Auth memory a = _signAuth(userPk, 50e6, PRINCIPAL, 2e6, bytes32("s1"));
        bytes32 nonce = _authNonce(user, PRINCIPAL, 2e6, bytes32("s1"));
        vm.prank(relayer);
        vm.expectRevert(bytes("FiatTokenV2: caller must be the payee"));
        usdc.receiveWithAuthorization(user, address(vault), 50e6, a.validAfter, a.validBefore, nonce, a.v, a.r, a.s);
    }

    function test_auth_notReplayableAsTransferWithAuthorization() public {
        Auth memory a = _signAuth(userPk, 50e6, PRINCIPAL, 2e6, bytes32("s1"));
        bytes32 nonce = _authNonce(user, PRINCIPAL, 2e6, bytes32("s1"));
        vm.prank(relayer);
        vm.expectRevert(bytes("FiatTokenV2: invalid signature"));
        usdc.transferWithAuthorization(user, relayer, 50e6, a.validAfter, a.validBefore, nonce, a.v, a.r, a.s);
    }

    function test_auth_otherVaultCannotUse() public {
        NiuMetaL1Vault other = new NiuMetaL1Vault(address(usdc), address(gov), address(auth), address(0), NiuMetaL1Vault.BudgetParams(1e27, 0, 1e27), MIN_DEPOSIT_USDC6);
        Auth memory a = _signAuth(userPk, 50e6, PRINCIPAL, 2e6, bytes32("s1"));
        vm.prank(relayer);
        vm.expectRevert(bytes("FiatTokenV2: invalid signature"));
        other.depositWithAuthorization(
            a.from, a.value, a.principal, a.maxFee, 0, a.validAfter, a.validBefore, a.salt, a.v, a.r, a.s
        );
    }

    function _signAuthWindow(uint256 pk, uint256 value, bytes32 salt, uint256 va, uint256 vb)
        internal
        view
        returns (Auth memory a)
    {
        a.from = vm.addr(pk);
        a.value = value;
        a.principal = PRINCIPAL;
        a.maxFee = 0;
        a.validAfter = va;
        a.validBefore = vb;
        a.salt = salt;
        bytes32 nonce = _authNonce(a.from, PRINCIPAL, 0, salt);
        (a.v, a.r, a.s) = vm.sign(pk, usdc.receiveAuthDigest(a.from, address(vault), value, va, vb, nonce));
    }

    // ── payout & atm timelock ────────────────────────────────────────────────
    function test_payout_onlyAtm() public {
        vm.prank(user);
        vault.deposit(100e6, PRINCIPAL);
        vm.expectRevert(NiuMetaL1Vault.L1V_NotAtm.selector);
        atm.pay(address(0xCAFE), 1e6); // not installed yet
        _installAtm(address(atm));
        vm.expectRevert(NiuMetaL1Vault.L1V_NotAtm.selector);
        vault.payout(bytes32(uint256(1)), address(0xCAFE), 1e6, address(0), 0, 0, type(uint256).max);
        vm.prank(address(gov));
        vm.expectRevert(NiuMetaL1Vault.L1V_NotAtm.selector);
        vault.payout(bytes32(uint256(1)), address(0xCAFE), 1e6, address(0), 0, 0, type(uint256).max);
        atm.pay(address(0xCAFE), 40e6);
        assertEq(usdc.balanceOf(address(0xCAFE)), 40e6);
        assertEq(vault.totalPaidOut(), 40e6);
    }

    function test_payout_gasProbe() public {
        vm.prank(user);
        vault.deposit(100e6, PRINCIPAL);
        _installAtm(address(atm));
        atm.pay(address(0xCAFE), 1e6);
        atm.pay(address(0xCAFE), 1e6);
        atm.pay(address(0xCAFF), 1e6);
    }

    function test_payout_rejects() public {
        vm.prank(user);
        vault.deposit(100e6, PRINCIPAL);
        _installAtm(address(atm));
        vm.expectRevert(NiuMetaL1Vault.L1V_BadRecipient.selector);
        atm.pay(address(0), 1);
        vm.expectRevert(NiuMetaL1Vault.L1V_BadRecipient.selector);
        atm.pay(address(vault), 1);
        vm.expectRevert(NiuMetaL1Vault.L1V_ZeroAmount.selector);
        atm.pay(address(1), 0);
        vm.expectRevert(NiuMetaL1Vault.L1V_PayoutExceedsDeposits.selector);
        atm.pay(address(1), 100e6 + 1);
    }

    function test_payout_withFee() public {
        vm.prank(user);
        vault.deposit(100e6, PRINCIPAL);
        _installAtm(address(atm));
        bytes32 id = keccak256("fee-1");
        atm.payFee(id, address(0xCAFE), 30e6, address(0xFEE), 2e6);
        assertEq(usdc.balanceOf(address(0xCAFE)), 30e6);
        assertEq(usdc.balanceOf(address(0xFEE)), 2e6);
        assertEq(vault.totalPaidOut(), 32e6);
        assertEq(usdc.balanceOf(address(vault)), 68e6);
        vm.expectRevert(NiuMetaL1Vault.L1V_WithdrawalAlreadyPaid.selector);
        atm.payFee(id, address(0xCAFE), 30e6, address(0xFEE), 2e6);
    }

    function test_payout_feeRejects() public {
        vm.prank(user);
        vault.deposit(100e6, PRINCIPAL);
        _installAtm(address(atm));
        vm.expectRevert(NiuMetaL1Vault.L1V_BadFeeRecipient.selector);
        atm.payFee(keccak256("a"), address(1), 1e6, address(0), 1);
        vm.expectRevert(NiuMetaL1Vault.L1V_BadFeeRecipient.selector);
        atm.payFee(keccak256("a"), address(1), 1e6, address(vault), 1);
        // amount + fee over the accounting cap
        vm.expectRevert(NiuMetaL1Vault.L1V_PayoutExceedsDeposits.selector);
        atm.payFee(keccak256("a"), address(1), 99e6, address(2), 1e6 + 1);
        // fee == 0 ignores feeTo
        atm.payFee(keccak256("a"), address(1), 1e6, address(0), 0);
        // paused: whole call rejected
        vm.prank(address(gov));
        vault.pause();
        vm.expectRevert(NiuMetaL1Vault.L1V_Paused.selector);
        atm.payFee(keccak256("b"), address(1), 1e6, address(2), 1e6);
        assertFalse(vault.withdrawalPaid(keccak256("b")));
    }

    function test_payout_zeroId_rejected() public {
        vm.prank(user);
        vault.deposit(100e6, PRINCIPAL);
        _installAtm(address(atm));
        vm.expectRevert(NiuMetaL1Vault.L1V_ZeroWithdrawalId.selector);
        atm.payId(bytes32(0), address(1), 1e6);
    }

    function test_payout_duplicateId_rejected() public {
        vm.prank(user);
        vault.deposit(100e6, PRINCIPAL);
        _installAtm(address(atm));
        bytes32 id = keccak256("leaf-1");
        atm.payId(id, address(1), 1e6);
        assertTrue(vault.withdrawalPaid(id));
        vm.expectRevert(NiuMetaL1Vault.L1V_WithdrawalAlreadyPaid.selector);
        atm.payId(id, address(1), 1e6);
        vm.expectRevert(NiuMetaL1Vault.L1V_WithdrawalAlreadyPaid.selector);
        atm.payId(id, address(2), 2e6); // different recipient/amount, same id
        assertEq(vault.totalPaidOut(), 1e6);
    }

    function test_payout_idSurvivesAtmSwitch() public {
        vm.prank(user);
        vault.deposit(100e6, PRINCIPAL);
        _installAtm(address(atm));
        bytes32 id = keccak256("leaf-old");
        atm.payId(id, address(1), 1e6);
        L1VaultMockAtm2 atm2 = new L1VaultMockAtm2(IL1VaultPayout(address(vault)));
        _installAtm(address(atm2));
        vm.expectRevert(NiuMetaL1Vault.L1V_WithdrawalAlreadyPaid.selector);
        atm2.payId(id, address(1), 1e6);
        atm2.payId(keccak256("leaf-new"), address(1), 1e6);
    }

    function test_payout_capIgnoresDonations() public {
        vm.prank(user);
        vault.deposit(MIN_DEPOSIT_USDC6, PRINCIPAL);
        usdc.mint(address(vault), 1_000e6); // direct transfer, never credited
        _installAtm(address(atm));
        vm.expectRevert(NiuMetaL1Vault.L1V_PayoutExceedsDeposits.selector);
        atm.pay(address(1), MIN_DEPOSIT_USDC6 + 1e6);
        atm.pay(address(1), MIN_DEPOSIT_USDC6);
    }

    // ── payoutMany (D-22) ────────────────────────────────────────────────────

    function _many(uint256 n, uint256 amt, uint256 salt)
        internal
        pure
        returns (bytes32[] memory ids, address[] memory tos, uint256[] memory amounts)
    {
        ids = new bytes32[](n);
        tos = new address[](n);
        amounts = new uint256[](n);
        for (uint256 i = 0; i < n; i++) {
            ids[i] = keccak256(abi.encode("many", salt, i));
            tos[i] = address(uint160(0xC000 + i));
            amounts[i] = amt + i;
        }
    }

    function test_payoutMany_basic_oneFeeTransfer() public {
        vm.prank(user);
        vault.deposit(100e6, PRINCIPAL);
        _installAtm(address(atm));
        (bytes32[] memory ids, address[] memory tos, uint256[] memory amts) = _many(3, 10e6, 1);
        vm.recordLogs();
        atm.payMany(ids, tos, amts, address(0xFEE), 3e6);
        for (uint256 i = 0; i < 3; i++) {
            assertEq(usdc.balanceOf(tos[i]), 10e6 + i);
            assertTrue(vault.withdrawalPaid(ids[i]));
        }
        assertEq(usdc.balanceOf(address(0xFEE)), 3e6);
        assertEq(vault.totalPaidOut(), 30e6 + 3 + 3e6);
        assertEq(usdc.balanceOf(address(vault)), 100e6 - (30e6 + 3 + 3e6));
        // exactly one fee transfer to feeTo
        Vm.Log[] memory logs = vm.getRecordedLogs();
        bytes32 xfer = keccak256("Transfer(address,address,uint256)");
        uint256 toFee;
        for (uint256 i = 0; i < logs.length; i++) {
            if (logs[i].topics[0] == xfer && address(uint160(uint256(logs[i].topics[2]))) == address(0xFEE)) toFee++;
        }
        assertEq(toFee, 1);
        // fee 0 ignores feeTo
        (ids, tos, amts) = _many(2, 1e6, 2);
        atm.payMany(ids, tos, amts, address(0), 0);
        assertEq(usdc.balanceOf(tos[0]), 1e6 + 10e6);
    }

    function test_payoutMany_duplicateInCall_revertsWhole() public {
        vm.prank(user);
        vault.deposit(100e6, PRINCIPAL);
        _installAtm(address(atm));
        (bytes32[] memory ids, address[] memory tos, uint256[] memory amts) = _many(3, 1e6, 3);
        ids[2] = ids[0];
        vm.expectRevert(NiuMetaL1Vault.L1V_WithdrawalAlreadyPaid.selector);
        atm.payMany(ids, tos, amts, address(0xFEE), 1);
        assertFalse(vault.withdrawalPaid(ids[0]));
        assertFalse(vault.withdrawalPaid(ids[1]));
        assertEq(vault.totalPaidOut(), 0);
        assertEq(usdc.balanceOf(tos[0]), 0);
    }

    function test_payoutMany_alreadyPaid_revertsWhole() public {
        vm.prank(user);
        vault.deposit(100e6, PRINCIPAL);
        _installAtm(address(atm));
        (bytes32[] memory ids, address[] memory tos, uint256[] memory amts) = _many(3, 1e6, 4);
        atm.payId(ids[1], address(1), 1e6); // paid via single payout
        vm.expectRevert(NiuMetaL1Vault.L1V_WithdrawalAlreadyPaid.selector);
        atm.payMany(ids, tos, amts, address(0), 0);
        assertFalse(vault.withdrawalPaid(ids[0]));
        // and the reverse: paid via payoutMany ⇒ single payout rejected
        (ids, tos, amts) = _many(2, 1e6, 5);
        atm.payMany(ids, tos, amts, address(0), 0);
        vm.expectRevert(NiuMetaL1Vault.L1V_WithdrawalAlreadyPaid.selector);
        atm.payId(ids[0], address(1), 1e6);
    }

    function test_payoutMany_zeroId_rejected() public {
        vm.prank(user);
        vault.deposit(100e6, PRINCIPAL);
        _installAtm(address(atm));
        (bytes32[] memory ids, address[] memory tos, uint256[] memory amts) = _many(3, 1e6, 6);
        ids[1] = bytes32(0);
        vm.expectRevert(NiuMetaL1Vault.L1V_ZeroWithdrawalId.selector);
        atm.payMany(ids, tos, amts, address(0), 0);
        assertFalse(vault.withdrawalPaid(ids[0]), "first item rolled back");
    }

    function test_payoutMany_crossAtmReplay_rejected() public {
        vm.prank(user);
        vault.deposit(100e6, PRINCIPAL);
        _installAtm(address(atm));
        (bytes32[] memory ids, address[] memory tos, uint256[] memory amts) = _many(2, 1e6, 7);
        atm.payMany(ids, tos, amts, address(0xFEE), 1);
        L1VaultMockAtm2 atm2 = new L1VaultMockAtm2(IL1VaultPayout(address(vault)));
        _installAtm(address(atm2));
        // old atm lost power
        (bytes32[] memory fresh, address[] memory t2, uint256[] memory a2) = _many(1, 1e6, 8);
        vm.expectRevert(NiuMetaL1Vault.L1V_NotAtm.selector);
        atm.payMany(fresh, t2, a2, address(0), 0);
        // new atm cannot re-pay ids paid by the old one, in batch or singly
        vm.expectRevert(NiuMetaL1Vault.L1V_WithdrawalAlreadyPaid.selector);
        atm2.payMany(ids, tos, amts, address(0), 0);
        vm.expectRevert(NiuMetaL1Vault.L1V_WithdrawalAlreadyPaid.selector);
        atm2.payId(ids[1], tos[1], amts[1]);
        atm2.payMany(fresh, t2, a2, address(0), 0);
    }

    function test_payoutMany_paused_and_onlyAtm() public {
        vm.prank(user);
        vault.deposit(100e6, PRINCIPAL);
        (bytes32[] memory ids, address[] memory tos, uint256[] memory amts) = _many(2, 1e6, 9);
        vm.expectRevert(NiuMetaL1Vault.L1V_NotAtm.selector);
        atm.payMany(ids, tos, amts, address(0), 0); // not installed yet
        _installAtm(address(atm));
        vm.expectRevert(NiuMetaL1Vault.L1V_NotAtm.selector);
        vault.payoutMany(ids, tos, amts, address(0), 0, 0, type(uint256).max);
        vm.prank(address(gov));
        vault.pause();
        vm.expectRevert(NiuMetaL1Vault.L1V_Paused.selector);
        atm.payMany(ids, tos, amts, address(0), 0);
        vm.prank(address(gov));
        vault.unpause();
        atm.payMany(ids, tos, amts, address(0), 0);
    }

    function test_payoutMany_rejects() public {
        vm.prank(user);
        vault.deposit(100e6, PRINCIPAL);
        _installAtm(address(atm));
        (bytes32[] memory ids, address[] memory tos, uint256[] memory amts) = _many(2, 1e6, 10);
        bytes32[] memory none = new bytes32[](0);
        address[] memory noTo = new address[](0);
        uint256[] memory noAmt = new uint256[](0);
        vm.expectRevert(NiuMetaL1Vault.L1V_LengthMismatch.selector);
        atm.payMany(none, noTo, noAmt, address(0), 0);
        address[] memory oneTo = new address[](1);
        oneTo[0] = address(1);
        vm.expectRevert(NiuMetaL1Vault.L1V_LengthMismatch.selector);
        atm.payMany(ids, oneTo, amts, address(0), 0);
        tos[1] = address(vault);
        vm.expectRevert(NiuMetaL1Vault.L1V_BadRecipient.selector);
        atm.payMany(ids, tos, amts, address(0), 0);
        tos[1] = address(0);
        vm.expectRevert(NiuMetaL1Vault.L1V_BadRecipient.selector);
        atm.payMany(ids, tos, amts, address(0), 0);
        tos[1] = address(2);
        amts[0] = 0;
        vm.expectRevert(NiuMetaL1Vault.L1V_ZeroAmount.selector);
        atm.payMany(ids, tos, amts, address(0), 0);
        amts[0] = 1e6;
        vm.expectRevert(NiuMetaL1Vault.L1V_BadFeeRecipient.selector);
        atm.payMany(ids, tos, amts, address(0), 1);
        vm.expectRevert(NiuMetaL1Vault.L1V_BadFeeRecipient.selector);
        atm.payMany(ids, tos, amts, address(vault), 1);
        // Σ amounts + fee over the accounting cap (fee counts)
        amts[0] = 50e6;
        amts[1] = 50e6;
        vm.expectRevert(NiuMetaL1Vault.L1V_PayoutExceedsDeposits.selector);
        atm.payMany(ids, tos, amts, address(3), 1);
        atm.payMany(ids, tos, amts, address(3), 0);
        assertEq(vault.totalPaidOut(), 100e6);
    }

    /// @notice Conservation over random mixed single / batched payouts.
    function testFuzz_payoutMany_conservation(uint256 seed, uint8 nRaw, uint64 feeRaw) public {
        uint256 n = bound(nRaw, 1, 40);
        usdc.mint(user, 1e15);
        vm.prank(user);
        vault.deposit(1e15, PRINCIPAL);
        _installAtm(address(atm));
        bytes32[] memory ids = new bytes32[](n);
        address[] memory tos = new address[](n);
        uint256[] memory amts = new uint256[](n);
        uint256 sum;
        for (uint256 i = 0; i < n; i++) {
            uint256 r = uint256(keccak256(abi.encode(seed, i)));
            ids[i] = bytes32(r | 1);
            tos[i] = address(uint160(0x10000 + i));
            amts[i] = bound(r >> 8, 1, 1e12);
            sum += amts[i];
        }
        uint256 fee = bound(feeRaw, 0, 1e12);
        uint256 vaultBefore = usdc.balanceOf(address(vault));
        atm.payMany(ids, tos, amts, address(0xFEE), fee);
        uint256 got;
        for (uint256 i = 0; i < n; i++) {
            got += usdc.balanceOf(tos[i]);
        }
        assertEq(got, sum);
        assertEq(usdc.balanceOf(address(0xFEE)), fee);
        assertEq(vaultBefore - usdc.balanceOf(address(vault)), sum + fee);
        assertEq(vault.totalPaidOut(), sum + fee);
        assertEq(usdc.balanceOf(address(vault)), uint256(vault.totalDeposited()) - vault.totalPaidOut());
        // every id is now a nullifier: replay of any single one fails
        uint256 k = bound(seed, 0, n - 1);
        vm.expectRevert(NiuMetaL1Vault.L1V_WithdrawalAlreadyPaid.selector);
        atm.payId(ids[k], tos[k], 1);
    }

    function test_atm_timelock() public {
        vm.prank(user);
        vault.deposit(100e6, PRINCIPAL);
        vm.expectRevert(NiuMetaL1Vault.L1V_NotGovernance.selector);
        vault.proposeAtm(address(atm));
        vm.prank(address(gov));
        vault.proposeAtm(address(atm));
        vm.warp(block.timestamp + 3 days - 1);
        vm.expectRevert(NiuMetaL1Vault.L1V_TimelockNotExpired.selector);
        vault.executeAtm();
        vm.warp(block.timestamp + 1);
        vm.prank(address(0x1234)); // permissionless execute
        vault.executeAtm();
        assertEq(vault.atm(), address(atm));
        assertEq(vault.pendingAtm(), address(0));
        vm.expectRevert(NiuMetaL1Vault.L1V_NoPendingAtm.selector);
        vault.executeAtm();
    }

    function test_atm_switch_oldAtmLosesPower() public {
        vm.prank(user);
        vault.deposit(100e6, PRINCIPAL);
        _installAtm(address(atm));
        L1VaultMockAtm2 atm2 = new L1VaultMockAtm2(IL1VaultPayout(address(vault)));
        vm.prank(address(gov));
        vault.proposeAtm(address(atm2));
        atm.pay(address(1), 1e6); // old still valid during timelock
        vm.warp(block.timestamp + 3 days);
        vault.executeAtm();
        vm.expectRevert(NiuMetaL1Vault.L1V_NotAtm.selector);
        atm.pay(address(1), 1e6);
        atm2.pay(address(1), 1e6);
    }

    function test_atm_proposeRejects() public {
        vm.startPrank(address(gov));
        vm.expectRevert(NiuMetaL1Vault.L1V_BadAtm.selector);
        vault.proposeAtm(address(0));
        vm.expectRevert(NiuMetaL1Vault.L1V_BadAtm.selector);
        vault.proposeAtm(address(vault));
        vm.expectRevert(NiuMetaL1Vault.L1V_BadAtm.selector);
        vault.proposeAtm(address(usdc));
        vm.expectRevert(NiuMetaL1Vault.L1V_NotContract.selector);
        vault.proposeAtm(address(0xabcd));
        vm.stopPrank();
    }

    /// @dev Privilege audit (2026-11-09): `cancelAtm` was removed as non-essential. A pending proposal is
    ///      withdrawn by a later governance proposal (replaces it) or invalidated by a governance pause (or a
    ///      threshold pause meeting the R-H1 threshold). Renamed 2026-11-10 from `test_atm_cancel`.
    function test_atm_noCancel_laterProposalReplaces_govPauseInvalidates() public {
        L1VaultMockAtm2 atm2 = new L1VaultMockAtm2(IL1VaultPayout(address(vault)));
        vm.prank(address(gov));
        vault.proposeAtm(address(atm));
        vm.expectRevert(NiuMetaL1Vault.L1V_NotGovernance.selector);
        vault.proposeAtm(address(atm2));
        (bool ok,) = address(vault).call(abi.encodeWithSignature("cancelAtm()"));
        assertFalse(ok, "no cancel entry point");
        vm.prank(address(gov));
        vault.proposeAtm(address(atm2)); // replaces the pending proposal
        assertEq(vault.pendingAtm(), address(atm2));
        vm.prank(address(gov));
        vault.pause(); // any pause invalidates it
        vm.warp(block.timestamp + 3 days);
        vm.expectRevert(NiuMetaL1Vault.L1V_ProposalInvalidatedByPause.selector);
        vault.executeAtm();
    }

    function test_atm_pauseInvalidatesProposal() public {
        vm.prank(address(gov));
        vault.proposeAtm(address(atm));
        _thresholdPause(bytes32("a1"));
        vm.prank(address(gov));
        vault.unpause();
        vm.warp(block.timestamp + 3 days);
        vm.expectRevert(NiuMetaL1Vault.L1V_ProposalInvalidatedByPause.selector);
        vault.executeAtm();
    }

    function test_atm_proposalDuringPause_executable() public {
        vm.prank(address(gov));
        vault.pause();
        vm.prank(address(gov));
        vault.proposeAtm(address(atm));
        vm.warp(block.timestamp + 3 days);
        vault.executeAtm(); // replacing a faulty atm while paused is allowed
        assertEq(vault.atm(), address(atm));
    }

    function test_atm_codehashChange_rejected() public {
        vm.prank(address(gov));
        vault.proposeAtm(address(atm));
        vm.etch(address(atm), address(new L1VaultMockAtm2(IL1VaultPayout(address(vault)))).code);
        vm.warp(block.timestamp + 3 days);
        vm.expectRevert(NiuMetaL1Vault.L1V_CodehashChanged.selector);
        vault.executeAtm();
    }

    // ── pause ────────────────────────────────────────────────────────────────
    function _thresholdPause(bytes32 alertId) internal {
        NiuMetaL1Vault.PauseIntent memory it = _intent(alertId);
        (bytes memory bf, bytes[] memory sigs) = _pauseSigs(it, 0x07); // seats 0,1,2
        vm.prank(address(0x5150)); // anyone submits
        vault.pauseWithThreshold(it, bf);
    }

    function test_pause_threshold_stopsDepositAndPayout() public {
        vm.prank(user);
        vault.deposit(100e6, PRINCIPAL);
        _installAtm(address(atm));
        uint256 bal = usdc.balanceOf(address(vault));
        _thresholdPause(bytes32("alert"));
        assertTrue(vault.paused());
        assertEq(usdc.balanceOf(address(vault)), bal); // no funds moved
        vm.prank(user);
        vm.expectRevert(NiuMetaL1Vault.L1V_Paused.selector);
        vault.deposit(MIN_DEPOSIT_USDC6, PRINCIPAL);
        Auth memory a = _signAuth(userPk, MIN_DEPOSIT_USDC6, PRINCIPAL, 0, bytes32("p"));
        vm.prank(relayer);
        vm.expectRevert(NiuMetaL1Vault.L1V_Paused.selector);
        _submitAuth(a, 0);
        vm.expectRevert(NiuMetaL1Vault.L1V_Paused.selector);
        atm.pay(address(1), 1e6);
        // unpause: governance only
        vm.expectRevert(NiuMetaL1Vault.L1V_NotGovernance.selector);
        vault.unpause();
        vm.prank(address(gov));
        vault.unpause();
        atm.pay(address(1), 1e6);
        vm.prank(relayer);
        _submitAuth(a, 0);
    }

    function test_pause_threshold_belowM_fails() public {
        NiuMetaL1Vault.PauseIntent memory it = _intent(bytes32("x"));
        (bytes memory bf, bytes[] memory sigs) = _pauseSigs(it, 0x03); // 2 < M
        vm.expectRevert(NiuMetaL1Vault.L1V_ThresholdNotMet.selector);
        vault.pauseWithThreshold(it, bf);
    }

    function test_pause_threshold_tamperedIntent_fails() public {
        NiuMetaL1Vault.PauseIntent memory it = _intent(bytes32("x"));
        (bytes memory bf, bytes[] memory sigs) = _pauseSigs(it, 0x07);
        it.alertId = bytes32("y");
        vm.expectRevert(bytes("sig"));
        vault.pauseWithThreshold(it, bf);
    }

    function test_pause_threshold_replayAfterUnpause_fails() public {
        NiuMetaL1Vault.PauseIntent memory it = _intent(bytes32("x"));
        (bytes memory bf, bytes[] memory sigs) = _pauseSigs(it, 0x07);
        vault.pauseWithThreshold(it, bf);
        vm.prank(address(gov));
        vault.unpause();
        vm.expectRevert(NiuMetaL1Vault.L1V_AlertAlreadyConsumed.selector);
        vault.pauseWithThreshold(it, bf);
    }

    /// @dev Renamed 2026-11-10 from `test_pause_threshold_windowAndEpoch` (the authority epoch was removed;
    ///      `setEpoch` on the mock now models "committee not acceptable").
    function test_pause_threshold_intentWindow_committeeNotAcceptable_zeroAlertId() public {
        NiuMetaL1Vault.PauseIntent memory it = _intent(bytes32("w"));
        it.validBefore = it.validAfter + 1201;
        (bytes memory bf, bytes[] memory sigs) = _pauseSigs(it, 0x07);
        vm.expectRevert(NiuMetaL1Vault.L1V_IntentWindowInvalid.selector);
        vault.pauseWithThreshold(it, bf);

        it = _intent(bytes32("w"));
        (bf, sigs) = _pauseSigs(it, 0x07);
        vm.warp(it.validBefore + 1);
        vm.expectRevert(NiuMetaL1Vault.L1V_IntentOutsideWindow.selector);
        vault.pauseWithThreshold(it, bf);

        vm.warp(it.validAfter + 1);
        auth.setEpoch(2);
        vm.expectRevert(NiuMetaL1Vault.L1V_CommitteeNotAcceptable.selector);
        vault.pauseWithThreshold(it, bf);

        NiuMetaL1Vault.PauseIntent memory z = _intent(bytes32(0));
        vm.expectRevert(NiuMetaL1Vault.L1V_ZeroAlertId.selector);
        vault.pauseWithThreshold(z, bf);
    }

    function test_pause_governance() public {
        vm.expectRevert(NiuMetaL1Vault.L1V_NotGovernance.selector);
        vault.pause();
        vm.prank(address(gov));
        vault.pause();
        assertTrue(vault.paused());
        assertEq(vault.pauseGeneration(), 1);
        vm.prank(address(gov));
        vault.unpause();
        vm.prank(address(gov));
        vm.expectRevert(NiuMetaL1Vault.L1V_NotPaused.selector);
        vault.unpause();
    }

    function test_pause_crossVaultReplay_fails() public {
        NiuMetaL1Vault other = new NiuMetaL1Vault(address(usdc), address(gov), address(auth), address(0), NiuMetaL1Vault.BudgetParams(1e27, 0, 1e27), MIN_DEPOSIT_USDC6);
        NiuMetaL1Vault.PauseIntent memory it = _intent(bytes32("x"));
        (bytes memory bf, bytes[] memory sigs) = _pauseSigs(it, 0x07);
        vm.expectRevert(bytes("sig"));
        other.pauseWithThreshold(it, bf);
    }
}
