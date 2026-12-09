// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;
import {MIN_DEPOSIT_USDC6} from "./L1VaultMocks.sol";

import {Test} from "forge-std/Test.sol";
import {L1VaultBase} from "./L1VaultBase.sol";
import {NiuMetaL1Vault} from "../../src/Ethereum/NiuMetaL1Vault.sol";
import {L1VaultMockFiatToken, L1VaultMockAtm} from "./L1VaultMocks.sol";

contract L1VaultHandler is Test {
    NiuMetaL1Vault internal vault;
    L1VaultMockFiatToken internal usdc;
    L1VaultMockAtm internal atm;
    uint256 internal salt;
    uint256 internal idSeq;
    bytes32 internal lastId;

    uint256 public ghostNetIn;
    uint256 public ghostOut;
    uint256 public ghostFees;

    constructor(NiuMetaL1Vault v, L1VaultMockFiatToken u, L1VaultMockAtm a) {
        vault = v;
        usdc = u;
        atm = a;
    }

    function deposit(uint256 pkSeed, uint96 amount, bytes32 principal) external {
        amount = uint96(bound(amount, MIN_DEPOSIT_USDC6, 1e15));
        if (principal == bytes32(0)) principal = bytes32(uint256(1));
        address who = vm.addr(bound(pkSeed, 1, 1e6));
        usdc.mint(who, amount);
        vm.startPrank(who);
        usdc.approve(address(vault), amount);
        vault.deposit(amount, principal);
        vm.stopPrank();
        ghostNetIn += amount;
    }

    function depositAuth(uint256 pkSeed, uint96 value, uint96 maxFee, uint96 fee, bytes32 principal) external {
        value = uint96(bound(value, MIN_DEPOSIT_USDC6 + 1, 1e15));
        maxFee = uint96(bound(maxFee, 0, value - 1));
        // net value − fee must reach the vault minimum (C-8 P-11)
        fee = uint96(bound(fee, 0, maxFee < value - MIN_DEPOSIT_USDC6 ? maxFee : value - MIN_DEPOSIT_USDC6));
        if (principal == bytes32(0)) principal = bytes32(uint256(2));
        uint256 pk = bound(pkSeed, 1, 1e6);
        address from = vm.addr(pk);
        usdc.mint(from, value);
        bytes32 s = bytes32(++salt);
        bytes32 nonce = vault.depositAuthNonce(from, principal, maxFee, s);
        uint256 va = block.timestamp - 1;
        uint256 vb = block.timestamp + 1 days;
        (uint8 v, bytes32 r, bytes32 ss) =
            vm.sign(pk, usdc.receiveAuthDigest(from, address(vault), value, va, vb, nonce));
        vm.prank(address(0xBEEF));
        vault.depositWithAuthorization(from, value, principal, maxFee, fee, va, vb, s, v, r, ss);
        ghostNetIn += value - fee;
        ghostFees += fee;
    }

    function payout(address to, uint256 amount) external {
        if (to == address(0) || to == address(vault)) to = address(0xCAFE);
        uint256 avail = vault.totalDeposited() - vault.totalPaidOut();
        if (avail == 0) return;
        amount = bound(amount, 1, avail);
        uint256 fee = (amount == avail) ? 0 : bound(uint256(keccak256(abi.encode(amount, idSeq))), 0, avail - amount);
        bytes32 id = keccak256(abi.encode("h", ++idSeq));
        atm.payFee(id, to, amount, address(0xFEE), fee);
        ghostOut += amount + fee;
        lastId = id;
    }

    function payoutMany(uint8 nRaw, uint256 amtSeed, uint256 fee) external {
        uint256 avail = vault.totalDeposited() - vault.totalPaidOut();
        uint256 n = bound(nRaw, 1, 8);
        if (avail < n) return;
        bytes32[] memory ids = new bytes32[](n);
        address[] memory tos = new address[](n);
        uint256[] memory amts = new uint256[](n);
        uint256 per = avail / n;
        uint256 sum;
        for (uint256 i = 0; i < n; i++) {
            ids[i] = keccak256(abi.encode("hm", ++idSeq));
            tos[i] = address(uint160(0xCAFE + i));
            amts[i] = bound(uint256(keccak256(abi.encode(amtSeed, i))), 1, per);
            sum += amts[i];
        }
        fee = bound(fee, 0, avail - sum);
        atm.payMany(ids, tos, amts, address(0xFEE), fee);
        ghostOut += sum + fee;
        lastId = ids[n - 1];
    }

    /// @dev Replaying an already-paid id must always fail and move nothing.
    function replayPayout(address to, uint256 amount) external {
        if (lastId == bytes32(0)) return;
        if (to == address(0) || to == address(vault)) to = address(0xCAFE);
        amount = bound(amount, 1, 1e15);
        try atm.payId(lastId, to, amount) {
            revert("replay succeeded");
        } catch {}
    }
}

contract L1VaultInvariantTest is L1VaultBase {
    L1VaultHandler internal handler;

    function setUp() public override {
        super.setUp();
        _installAtm(address(atm));
        handler = new L1VaultHandler(vault, usdc, atm);
        targetContract(address(handler));
    }

    /// @dev Conservation: vault balance == Σ net deposits − Σ payouts.
    function invariant_conservation() public view {
        assertEq(usdc.balanceOf(address(vault)), handler.ghostNetIn() - handler.ghostOut());
        assertEq(uint256(vault.totalDeposited()), handler.ghostNetIn());
        assertEq(vault.totalPaidOut(), handler.ghostOut());
        assertEq(usdc.balanceOf(address(vault)), uint256(vault.totalDeposited()) - vault.totalPaidOut());
    }

    /// @dev Stateless fuzz variant over an explicit op sequence.
    function testFuzz_sequenceConservation(uint96[8] calldata amounts, uint8 opsMask) public {
        uint256 netIn;
        uint256 out;
        for (uint256 i = 0; i < 8; i++) {
            uint256 amt = bound(amounts[i], 1, 1e12);
            if ((opsMask >> i) & 1 == 0 || netIn == out) {
                amt = bound(amounts[i], MIN_DEPOSIT_USDC6, 1e12);
                usdc.mint(user, amt);
                vm.prank(user);
                vault.deposit(amt, PRINCIPAL);
                netIn += amt;
            } else {
                amt = bound(amt, 1, netIn - out);
                atm.pay(address(0xD00D), amt);
                out += amt;
            }
            assertEq(usdc.balanceOf(address(vault)), netIn - out);
        }
    }
}
