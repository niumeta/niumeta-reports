// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;
import {MIN_DEPOSIT_USDC6} from "./L1VaultMocks.sol";

import {Test} from "forge-std/Test.sol";
import {NiuMetaL1Vault} from "../../src/Ethereum/NiuMetaL1Vault.sol";
import {IL1VaultPayout} from "../../src/Ethereum/IL1VaultPayout.sol";
import {
    L1VaultMockFiatToken,
    L1VaultMockPauseAuthority,
    L1VaultMockGovernance,
    L1VaultMockAtm,
    L1VaultMockVerifier
} from "./L1VaultMocks.sol";

abstract contract L1VaultBase is Test {
    L1VaultMockFiatToken internal usdc;
    L1VaultMockPauseAuthority internal auth;
    L1VaultMockGovernance internal gov;
    NiuMetaL1Vault internal vault;
    L1VaultMockAtm internal atm;

    uint256[] internal seatPks;
    uint256 internal constant SEATS = 5;
    uint256 internal constant M = 3;

    uint256 internal userPk = 0xA11CE;
    address internal user;
    address internal relayer = address(0xBEEF);
    bytes32 internal constant PRINCIPAL = bytes32(uint256(0x1234_5678));

    function setUp() public virtual {
        vm.warp(1_800_000_000);
        vm.roll(20_000_000);
        user = vm.addr(userPk);
        usdc = new L1VaultMockFiatToken();
        address[] memory keys = new address[](SEATS);
        for (uint256 i = 0; i < SEATS; i++) {
            seatPks.push(0x5EA7 + i);
            keys[i] = vm.addr(0x5EA7 + i);
        }
        auth = new L1VaultMockPauseAuthority(keys, M);
        gov = new L1VaultMockGovernance();
        vault = new NiuMetaL1Vault(address(usdc), address(gov), address(auth), address(0), NiuMetaL1Vault.BudgetParams(1e27, 0, 1e27), MIN_DEPOSIT_USDC6);
        atm = new L1VaultMockAtm(IL1VaultPayout(address(vault)));
        usdc.mint(user, 1_000_000e6);
        vm.prank(user);
        usdc.approve(address(vault), type(uint256).max);
    }


    function _installAtm(address a) internal {
        vm.prank(address(gov));
        vault.proposeAtm(a);
        vm.warp(block.timestamp + 3 days);
        vault.executeAtm();
    }

    function _commitOf(uint64 id, address depositor, bytes32 principal, uint256 net, uint256 blockNo)
        internal
        view
        returns (bytes32)
    {
        return keccak256(
            abi.encode(
                keccak256("NiuMeta_L1VaultDepositCommit_v1"),
                block.chainid,
                address(vault),
                id,
                depositor,
                principal,
                net,
                blockNo
            )
        );
    }

    function _authNonce(address from, bytes32 principal, uint256 maxFee, bytes32 salt)
        internal
        view
        returns (bytes32)
    {
        return keccak256(
            abi.encode(
                keccak256("NiuMeta_L1VaultDepositAuthNonce_v1"),
                block.chainid,
                address(vault),
                from,
                principal,
                maxFee,
                salt
            )
        );
    }

    struct Auth {
        address from;
        uint256 value;
        bytes32 principal;
        uint256 maxFee;
        uint256 validAfter;
        uint256 validBefore;
        bytes32 salt;
        uint8 v;
        bytes32 r;
        bytes32 s;
    }

    function _signAuth(uint256 pk, uint256 value, bytes32 principal, uint256 maxFee, bytes32 salt)
        internal
        view
        returns (Auth memory a)
    {
        a.from = vm.addr(pk);
        a.value = value;
        a.principal = principal;
        a.maxFee = maxFee;
        a.validAfter = block.timestamp - 1;
        a.validBefore = block.timestamp + 7 days;
        a.salt = salt;
        bytes32 nonce = _authNonce(a.from, principal, maxFee, salt);
        bytes32 digest =
            usdc.receiveAuthDigest(a.from, address(vault), value, a.validAfter, a.validBefore, nonce);
        (a.v, a.r, a.s) = vm.sign(pk, digest);
    }

    function _submitAuth(Auth memory a, uint256 fee) internal returns (uint64) {
        return vault.depositWithAuthorization(
            a.from, a.value, a.principal, a.maxFee, fee, a.validAfter, a.validBefore, a.salt, a.v, a.r, a.s
        );
    }

    function _pauseSigs(NiuMetaL1Vault.PauseIntent memory intent, uint256 signerMask)
        internal
        view
        returns (bytes memory bitfield, bytes[] memory sigs)
    {
        bytes32 body = keccak256(
            abi.encode(
                keccak256("NiuMeta_L1VaultPauseIntent_v2"),
                block.chainid,
                address(vault),
                intent.alertId,
                intent.validAfter,
                intent.validBefore
            )
        );
        uint256 count;
        for (uint256 i = 0; i < SEATS; i++) {
            if ((signerMask >> i) & 1 == 1) count++;
        }
        sigs = new bytes[](count);
        bitfield = new bytes(1);
        uint256 j;
        for (uint256 i = 0; i < SEATS; i++) {
            if ((signerMask >> i) & 1 == 1) {
                bytes32 d = auth.seatDigest(bytes("NiuMeta_L1VaultPauseCoSign_v1"), body, auth.currentEpoch(), uint8(i));
                (uint8 v, bytes32 r, bytes32 s) = vm.sign(seatPks[i], d);
                sigs[j++] = abi.encodePacked(r, s, v);
            }
        }
        bitfield[0] = bytes1(uint8(signerMask));
        // C-1 interface: the authority receives one opaque co-signature blob (mock: epoch ‖ bitfield ‖ sigs)
        bitfield = abi.encode(auth.currentEpoch(), bitfield, sigs);
    }

    function _intent(bytes32 alertId) internal view returns (NiuMetaL1Vault.PauseIntent memory i) {
        i.alertId = alertId;
        i.validAfter = uint64(block.timestamp - 10);
        i.validBefore = uint64(block.timestamp + 1000);
    }
}
