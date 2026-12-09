// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;
import {MIN_DEPOSIT_USDC6} from "./L1VaultMocks.sol";

import {L1VaultBase} from "./L1VaultBase.sol";

/// @notice Storage layout is normative for the P2 MPT verifier: recompute every slot off-chain
///         from the NatSpec formulas and compare with raw `vm.load`.
contract L1VaultCommitTest is L1VaultBase {
    uint256 internal constant SLOT_COMMIT_MAP = 0;
    uint256 internal constant SLOT_COUNTERS = 1;
    uint256 internal constant SLOT_PAID = 2;
    uint256 internal constant SLOT_ATM = 3;
    uint256 internal constant SLOT_PENDING = 4;
    uint256 internal constant SLOT_PENDING_HASH = 5;
    uint256 internal constant SLOT_PENDING_GEN = 6;
    uint256 internal constant SLOT_ALERT_MAP = 7;

    function _commitSlot(uint64 id) internal pure returns (bytes32) {
        return keccak256(abi.encode(uint256(id), SLOT_COMMIT_MAP));
    }

    function test_commitSlot_rawStorage_direct() public {
        vm.roll(20_000_123);
        vm.prank(user);
        vault.deposit(123_456_789, PRINCIPAL);
        bytes32 raw = vm.load(address(vault), _commitSlot(1));
        assertEq(raw, _commitOf(1, user, PRINCIPAL, 123_456_789, 20_000_123));
        // absent id ⇒ zero
        assertEq(vm.load(address(vault), _commitSlot(2)), bytes32(0));
    }

    function test_commitSlot_rawStorage_relayed() public {
        Auth memory a = _signAuth(userPk, 60e6, PRINCIPAL, 1e6, bytes32("salt"));
        vm.prank(relayer);
        _submitAuth(a, 400_000);
        // depositor = EIP-3009 `from` (not relayer); amount = net of Fee
        assertEq(vm.load(address(vault), _commitSlot(1)), _commitOf(1, user, PRINCIPAL, 60e6 - 400_000, block.number));
    }

    function test_packedSlots() public {
        vm.startPrank(user);
        vault.deposit(MIN_DEPOSIT_USDC6, PRINCIPAL);
        vault.deposit(MIN_DEPOSIT_USDC6 + 4e6, PRINCIPAL);
        vm.stopPrank();
        uint256 s1 = uint256(vm.load(address(vault), bytes32(SLOT_COUNTERS)));
        assertEq(uint64(s1), 2, "depositCount bits [0,64)");
        assertEq(uint128(s1 >> 64), 2 * MIN_DEPOSIT_USDC6 + 4e6, "totalDeposited bits [64,192)");
        assertEq(s1 >> 192, 0);

        vm.prank(address(gov));
        vault.proposeAtm(address(atm));
        uint256 s4 = uint256(vm.load(address(vault), bytes32(SLOT_PENDING)));
        assertEq(address(uint160(s4)), address(atm));
        assertEq(uint64(s4 >> 160), uint64(block.timestamp + 3 days));
        // C-11: slot 5 = pinned config hash (atm + verifiers + code hashes + vkeys / image ids)
        assertEq(vm.load(address(vault), bytes32(SLOT_PENDING_HASH)), vault.atmConfigHash(address(atm)));
        assertEq(uint256(vm.load(address(vault), bytes32(SLOT_PENDING_GEN))), 0);

        vm.warp(block.timestamp + 3 days);
        vault.executeAtm();
        atm.pay(address(1), 5e6);
        assertEq(uint256(vm.load(address(vault), bytes32(SLOT_PAID))), 5e6);

        vm.prank(address(gov));
        vault.pause();
        uint256 s3 = uint256(vm.load(address(vault), bytes32(SLOT_ATM)));
        assertEq(address(uint160(s3)), address(atm), "atm bits [0,160)");
        assertEq((s3 >> 160) & 0xff, 1, "paused bits [160,168)");
        assertEq(uint64(s3 >> 168), 1, "pauseGeneration bits [168,232)");
    }

    function test_alertMapSlot() public {
        _pauseOnce(bytes32("alert-1"));
        bytes32 slot = keccak256(abi.encode(bytes32("alert-1"), SLOT_ALERT_MAP));
        assertEq(uint256(vm.load(address(vault), slot)), 1);
    }

    function test_withdrawalPaidSlot() public {
        vm.prank(user);
        vault.deposit(MIN_DEPOSIT_USDC6, PRINCIPAL);
        _installAtm(address(atm));
        bytes32 id = keccak256("w");
        atm.payId(id, address(1), 1e6);
        assertEq(uint256(vm.load(address(vault), keccak256(abi.encode(id, uint256(8))))), 1);
    }

    function _pauseOnce(bytes32 id) internal {
        (bytes memory bf, bytes[] memory sigs) = _pauseSigs(_intent(id), 0x0e);
        vault.pauseWithThreshold(_intent(id), bf);
    }

    function testFuzz_commitRecompute(uint96 amount, bytes32 principal, uint32 blk) public {
        vm.assume(amount >= MIN_DEPOSIT_USDC6 && principal != bytes32(0));
        usdc.mint(user, amount);
        vm.roll(uint256(blk) + 1);
        vm.prank(user);
        uint64 id = vault.deposit(amount, principal);
        assertEq(vm.load(address(vault), _commitSlot(id)), _commitOf(id, user, principal, amount, uint256(blk) + 1));
    }
}
