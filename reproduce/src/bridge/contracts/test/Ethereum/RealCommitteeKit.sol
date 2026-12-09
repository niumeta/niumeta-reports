// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {Test} from "forge-std/Test.sol";
import {EthL1GenesisCommittee} from "../../script/EthL1GenesisCommittee.sol";

/// @notice Real BLS12-381 committees for tests that need the EIP-2537 precompiles (`--evm-version prague`):
///         129 deterministic keys (G1MSM), canonical order by compressed key, BLAKE3 `committeeRoot`, keccak
///         `pkRoot`, principals and real PoPs (G2MSM over the RFC 9380 hash of `"NIUMETA_POP_V1" ‖ principal`
///         with the consensus DST). L-3 (audit 2026-11-11): `_requireBls` makes a missing EIP-2537 visible —
///         `vm.skip` in a cancun run, a hard failure when `NIUMETA_REQUIRE_EIP2537=1` (release gate / Prague run).
abstract contract RealCommitteeKit is Test {
    uint256 internal constant BLS_R = 0x73eda753299d7d483339d80809a1d80553bda402fffe5bfeffffffff00000001;
    bytes internal constant G1_GEN =
        hex"0000000000000000000000000000000017f1d3a73197d7942695638c4fa9ac0fc3688c4f9774b905a14e3a3f171bac586c55e83ff97a1aeffb3af00adb22c6bb0000000000000000000000000000000008b3f481e3aaa0f1a09e30ed741d8ae4fcf5e095d5d00af600db18cb2c04b3edd03cc744a2888ae40caa232946c5e7e1";

    struct RealCommittee {
        bytes[] pks; // EIP-2537 G1, canonical order
        uint256[] sks;
        bytes32[] principals;
        bytes[] pops; // EIP-2537 G2
        bytes32[] leaves;
        bytes32 committeeRoot;
        bytes32 pkRoot;
    }

    /// @dev Real EIP-2537 present? Probes G1MSM (0x0c), which no cancun stand-in ever replaces.
    function _hasBls() internal view returns (bool) {
        (bool ok, bytes memory r) = address(0x0c).staticcall(abi.encodePacked(G1_GEN, uint256(1)));
        return ok && keccak256(r) == keccak256(G1_GEN);
    }

    /// @dev Skip visibly without EIP-2537, or fail when the run requires it (`NIUMETA_REQUIRE_EIP2537=1`).
    function _requireBls() internal {
        if (_hasBls()) return;
        require(!vm.envOr("NIUMETA_REQUIRE_EIP2537", false), "EIP-2537 required: run with --evm-version prague");
        vm.skip(true);
    }

    function _g1mul(uint256 sk) internal view returns (bytes memory pk) {
        (bool ok, bytes memory r) = address(0x0c).staticcall(abi.encodePacked(G1_GEN, sk));
        require(ok && r.length == 128, "g1msm");
        pk = r;
    }

    function _g2mul(bytes memory p, uint256 s) internal view returns (bytes memory q) {
        (bool ok, bytes memory r) = address(0x0e).staticcall(abi.encodePacked(p, s));
        require(ok && r.length == 256, "g2msm");
        q = r;
    }

    function _ckey(bytes memory pk) internal pure returns (bytes32 c0, bytes16 c1) {
        bytes memory c = EthL1GenesisCommittee.compress(pk);
        bytes32 w0;
        bytes32 w1;
        assembly ("memory-safe") {
            w0 := mload(add(c, 0x20))
            w1 := mload(add(c, 0x40))
        }
        c0 = w0;
        c1 = bytes16(w1);
    }

    function _realCommittee(uint256 seed) internal view returns (RealCommittee memory c) {
        uint256 n = 129;
        c.pks = new bytes[](n);
        c.sks = new uint256[](n);
        bytes32[] memory k0 = new bytes32[](n);
        bytes16[] memory k1 = new bytes16[](n);
        for (uint256 i = 0; i < n; i++) {
            c.sks[i] = (uint256(keccak256(abi.encode("real sk", seed, i))) % (BLS_R - 1)) + 1;
            c.pks[i] = _g1mul(c.sks[i]);
            (k0[i], k1[i]) = _ckey(c.pks[i]);
        }
        for (uint256 i = 1; i < n; i++) {
            uint256 j = i;
            while (j > 0 && (uint256(k0[j - 1]) > uint256(k0[j]) || (k0[j - 1] == k0[j] && uint128(k1[j - 1]) > uint128(k1[j])))) {
                (k0[j - 1], k0[j]) = (k0[j], k0[j - 1]);
                (k1[j - 1], k1[j]) = (k1[j], k1[j - 1]);
                (c.pks[j - 1], c.pks[j]) = (c.pks[j], c.pks[j - 1]);
                (c.sks[j - 1], c.sks[j]) = (c.sks[j], c.sks[j - 1]);
                j--;
            }
        }
        c.principals = new bytes32[](n);
        c.pops = new bytes[](n);
        c.leaves = new bytes32[](n);
        for (uint256 i = 0; i < n; i++) {
            c.principals[i] = keccak256(abi.encode("principal", seed, i));
            bytes memory h = EthL1GenesisCommittee.hashToG2(
                EthL1GenesisCommittee.popMessage(c.principals[i]), EthL1GenesisCommittee.POP_DST
            );
            c.pops[i] = _g2mul(h, c.sks[i]);
            c.leaves[i] = keccak256(c.pks[i]);
        }
        c.committeeRoot = EthL1GenesisCommittee.committeeRoot(c.pks);
        c.pkRoot = EthL1GenesisCommittee.pkRoot(c.pks);
    }

    /// @dev Aggregate signature of members in `mask` over an EIP-2537 G2 message point `hm`.
    function _aggSign(RealCommittee memory c, uint256 mask, bytes memory hm) internal view returns (bytes memory) {
        uint256 s;
        for (uint256 i = 0; i < 129; i++) {
            if ((mask >> i) & 1 == 1) s = addmod(s, c.sks[i], BLS_R);
        }
        return _g2mul(hm, s);
    }

    function _signerKeys(RealCommittee memory c, uint256 mask) internal pure returns (bytes memory out) {
        for (uint256 i = 0; i < 129; i++) {
            if ((mask >> i) & 1 == 1) out = bytes.concat(out, c.pks[i]);
        }
    }

    function _otherLeaves(RealCommittee memory c, uint256 mask) internal pure returns (bytes32[] memory o) {
        uint256 k;
        for (uint256 i = 0; i < 129; i++) {
            if ((mask >> i) & 1 == 0) k++;
        }
        o = new bytes32[](k);
        k = 0;
        for (uint256 i = 0; i < 129; i++) {
            if ((mask >> i) & 1 == 0) o[k++] = c.leaves[i];
        }
    }

    function _firstN(uint256 n) internal pure returns (uint256 m) {
        for (uint256 i = 0; i < n; i++) {
            m |= 1 << i;
        }
    }
}
