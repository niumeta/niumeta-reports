// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

// Independent security review PoCs (2026-11-09, T3). Not part of the normative test suite.
// Run: forge test --match-path 'test/review/ReviewVault.t.sol' --out out-review --cache-path cache-review

import {NiuMetaL1Vault} from "../../src/Ethereum/NiuMetaL1Vault.sol";
import {IL1VaultPayout} from "../../src/Ethereum/IL1VaultPayout.sol";
import {L1VaultBase} from "../Ethereum/L1VaultBase.sol";
import {L1VaultMockAtm2} from "../Ethereum/L1VaultMocks.sol";

contract ReviewVaultTest is L1VaultBase {
    L1VaultMockAtm2 internal atm2;

    function setUp() public override {
        super.setUp();
        _installAtm(address(atm));
        atm2 = new L1VaultMockAtm2(IL1VaultPayout(address(vault)));
    }

    function _intentNow(bytes32 alertId) internal view returns (NiuMetaL1Vault.PauseIntent memory i) {
        uint256 t = vm.getBlockTimestamp();
        i.alertId = alertId;
        i.validAfter = uint64(t - 10);
        i.validBefore = uint64(t + 1000);
    }

    function _thresholdPause(bytes32 alertId, uint256 reported) internal {
        NiuMetaL1Vault.PauseIntent memory it = _intentNow(alertId);
        (bytes memory cosign,) = _pauseSigs(it, 0x07);
        auth.setReportedSigners(reported);
        vault.pauseWithThreshold(it, cosign);
    }

    /// @notice R-M1 regression (was PoC "U-9 kept pause consumes the alert"): a 44..65 front-run of
    ///         an honest ≥ 66 co-signature pauses but keeps the proposal and does NOT consume the
    ///         alertId, so the honest transaction with the same alertId still lands and voids.
    function test_regress_RM1_keptPause_doesNotConsumeAlert() public {
        vm.prank(address(gov));
        vault.proposeAtm(address(atm2));
        bytes32 h = vault.pendingAtmConfigHash();
        _thresholdPause(keccak256("first"), 129);
        assertEq(vault.atmVoidCount(h), 1);
        vm.prank(address(gov));
        vault.unpause();
        vm.prank(address(gov));
        vault.proposeAtm(address(atm2));

        bytes32 alertA = keccak256("honest-alert");
        _thresholdPause(alertA, 50); // colluders' front-run
        assertTrue(vault.paused());
        assertEq(vault.pendingAtmGeneration(), vault.pauseGeneration(), "kept");
        assertFalse(vault.pauseAlertConsumed(alertA), "alert not burnt");

        _thresholdPause(alertA, 100); // the honest bundle still works
        assertTrue(vault.pauseAlertConsumed(alertA));
        assertEq(vault.atmVoidCount(h), 2);
        vm.warp(block.timestamp + 3 days);
        vm.expectRevert(NiuMetaL1Vault.L1V_ProposalInvalidatedByPause.selector);
        vault.executeAtm();
    }

    /// @notice R-H1 regression (was PoC "D-19 repeat void, no recovery"): with the 44 / 66 / 99
    ///         escalation a coalition of up to 98 signers voids the 1st and 2nd proposal of a config
    ///         hash but not the 3rd, whatever it combines (repeated pauses, fresh alertIds, keep-pauses).
    function test_regress_RH1_98signers_cannotBlockThirdProposal() public {
        uint256 t = vm.getBlockTimestamp();
        for (uint256 i = 0; i < 3; i++) {
            vm.prank(address(gov));
            vault.proposeAtm(address(atm2));
            t += 2 days;
            vm.warp(t);
            _thresholdPause(bytes32(uint256(0xF0F0 + i)), 98);
            // extra keep-pauses with fresh alert ids change nothing
            _thresholdPause(bytes32(uint256(0xE0E0 + i)), 98);
            t += 1 days + 1;
            vm.warp(t);
            if (i < 2) {
                vm.expectRevert(NiuMetaL1Vault.L1V_ProposalInvalidatedByPause.selector);
                vault.executeAtm();
                vm.prank(address(gov));
                vault.unpause();
            } else {
                vault.executeAtm(); // executes although the vault is paused
            }
        }
        assertEq(vault.atm(), address(atm2));
        assertEq(vault.atmVoidCount(vault.atmConfigHash(address(atm2))), 2);
    }

    /// @notice Residual (documented, needs ≥ 99 keys): a committee that can produce 99 signatures
    ///         still invalidates every proposal. R-H1 ruling bounds the attacker at ≤ 98.
    function test_residual_RH1_99signers_stillVoid() public {
        for (uint256 i = 0; i < 4; i++) {
            vm.prank(address(gov));
            vault.proposeAtm(address(atm2));
            _thresholdPause(bytes32(uint256(0xD0D0 + i)), 99);
            assertTrue(vault.pendingAtmGeneration() != vault.pauseGeneration());
            vm.prank(address(gov));
            vault.unpause();
        }
    }
}
