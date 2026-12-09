// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;
import {MIN_DEPOSIT_USDC6} from "./L1VaultMocks.sol";

import {console2} from "forge-std/console2.sol";
import {L1VaultBase} from "./L1VaultBase.sol";
import {NiuMetaL1Vault} from "../../src/Ethereum/NiuMetaL1Vault.sol";
import {IL1VaultPayout} from "../../src/Ethereum/IL1VaultPayout.sol";
import {L1VaultMockFiatToken, L1VaultMockAtm} from "./L1VaultMocks.sol";
import {L1VaultRealisticUSDCImpl, L1VaultRealisticUSDCProxy} from "./L1VaultRealisticUSDC.sol";

/// @notice Tx-level Gas probes. Run with `--isolate` so each call is its own transaction
///         (21 000 base + calldata + cold access included); read via `vm.lastCallGas`.
abstract contract L1VaultGasProbes is L1VaultBase {
    function _g(string memory label) internal view {
        console2.log(label, vm.lastCallGas().gasTotalUsed);
    }

    function test_gas_deposit() public {
        vm.prank(user);
        vault.deposit(MIN_DEPOSIT_USDC6, PRINCIPAL);
        _g("deposit first (fresh vault)");
        vm.prank(user);
        vault.deposit(MIN_DEPOSIT_USDC6, PRINCIPAL);
        _g("deposit steady #2");
        vm.prank(user);
        vault.deposit(MIN_DEPOSIT_USDC6, PRINCIPAL);
        _g("deposit steady #3");
    }

    function test_gas_depositWithAuthorization() public {
        vm.prank(user);
        vault.deposit(MIN_DEPOSIT_USDC6, PRINCIPAL); // vault + counters already non-zero
        usdc.mint(relayer, 1); // relayer already holds USDC
        Auth memory a = _signAuth(userPk, 60e6, PRINCIPAL, 1e6, bytes32("g1"));
        vm.prank(relayer);
        _submitAuth(a, 500_000);
        _g("depositWithAuthorization steady, fee>0, relayer has balance");
        Auth memory b = _signAuth(userPk, 60e6, PRINCIPAL, 0, bytes32("g2"));
        vm.prank(relayer);
        _submitAuth(b, 0);
        _g("depositWithAuthorization steady, fee=0");
        address freshRelayer = address(0xF00D);
        Auth memory c = _signAuth(userPk, 60e6, PRINCIPAL, 1e6, bytes32("g3"));
        vm.prank(freshRelayer);
        _submitAuth(c, 500_000);
        _g("depositWithAuthorization steady, fee>0, new relayer");
    }

    function test_gas_payout() public {
        vm.prank(user);
        vault.deposit(100e6, PRINCIPAL);
        _installAtm(address(atm));
        atm.payId(keccak256("g1"), address(0xCAFE), 1e6);
        _g("payout via atm, first payout, new recipient");
        atm.payId(keccak256("g2"), address(0xCAFF), 1e6);
        _g("payout via atm, steady, new recipient");
        atm.payId(keccak256("g3"), address(0xCAFF), 1e6);
        _g("payout via atm, steady, existing recipient");
        atm.payFee(keccak256("g4"), address(0xCAFF), 1e6, address(0xFEE1), 1e5);
        _g("payout fee>0, existing recipient, new feeTo");
        atm.payFee(keccak256("g5"), address(0xCAFF), 1e6, address(0xFEE1), 1e5);
        _g("payout fee>0, existing recipient, existing feeTo");
        atm.payFee(keccak256("g6"), address(0xCAF0), 1e6, address(0xFEE1), 1e5);
        _g("payout fee>0, new recipient, existing feeTo");
    }

    /// @dev D-22 batched payout: new recipients, existing feeTo, steady vault.
    function test_gas_payoutMany() public {
        vm.prank(user);
        vault.deposit(100e6, PRINCIPAL);
        _installAtm(address(atm));
        atm.payFee(keccak256("warm"), address(0xCAFE), 1e6, address(0xFEE1), 1e5); // feeTo has balance
        uint256[3] memory ns = [uint256(1), 10, 30];
        uint256 prevN;
        uint256 prevG;
        for (uint256 r = 0; r < 3; r++) {
            uint256 n = ns[r];
            bytes32[] memory ids = new bytes32[](n);
            address[] memory tos = new address[](n);
            uint256[] memory amts = new uint256[](n);
            for (uint256 i = 0; i < n; i++) {
                ids[i] = keccak256(abi.encode("gm", r, i));
                tos[i] = address(uint160(0xA0000 + r * 1000 + i));
                amts[i] = 1e5;
            }
            atm.payMany(ids, tos, amts, address(0xFEE1), 1e4 * n);
            uint256 used = vm.lastCallGas().gasTotalUsed;
            console2.log("payoutMany via atm, new recipients, existing feeTo, n =", n, used);
            if (r > 0) console2.log("   marginal per item =", (used - prevG) / (n - prevN));
            prevN = n;
            prevG = used;
        }
    }

    function test_gas_pause() public {
        NiuMetaL1Vault.PauseIntent memory it = _intent(bytes32("g"));
        (bytes memory bf, bytes[] memory sigs) = _pauseSigs(it, 0x07);
        vault.pauseWithThreshold(it, bf);
        _g("pauseWithThreshold 3-of-5 (mock authority)");
        vm.prank(address(gov));
        vault.unpause();
        _g("unpause (governance)");
        vm.prank(address(gov));
        vault.proposeAtm(address(atm));
        _g("proposeAtm");
        vm.warp(block.timestamp + 3 days);
        vault.executeAtm();
        _g("executeAtm");
    }
}

/// @notice Probes against the plain OZ-ERC20 FiatToken mock (lower bound).
contract L1VaultGasMockTest is L1VaultGasProbes {}

/// @notice Probes against the proxy + blacklist + EIP-712 approximation of mainnet USDC.
contract L1VaultGasRealisticTest is L1VaultGasProbes {
    function setUp() public override {
        super.setUp();
        L1VaultRealisticUSDCProxy proxy = new L1VaultRealisticUSDCProxy(address(new L1VaultRealisticUSDCImpl()));
        usdc = L1VaultMockFiatToken(address(proxy)); // ABI-compatible for the calls used here
        vault = new NiuMetaL1Vault(address(usdc), address(gov), address(auth), address(0), NiuMetaL1Vault.BudgetParams(1e27, 0, 1e27), MIN_DEPOSIT_USDC6);
        atm = new L1VaultMockAtm(IL1VaultPayout(address(vault)));
        usdc.mint(user, 1_000_000e6);
        vm.prank(user);
        usdc.approve(address(vault), type(uint256).max);
    }
}
