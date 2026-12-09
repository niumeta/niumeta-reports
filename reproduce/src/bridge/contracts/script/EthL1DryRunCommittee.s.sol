// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {Script} from "forge-std/Script.sol";
import {EthL1GenesisCommittee} from "./EthL1GenesisCommittee.sol";

/// @title EthL1DryRunCommittee — TEST-ONLY genesis committee for `script/dry_run_eth_l1_anvil.sh`
/// @notice Writes a deterministic 129-key BLS committee (public seed ⇒ public secret keys: NEVER a real
///         committee) in the `NIUMETA_GENESIS_COMMITTEE` file format of `DeployEthL1` (audit M-1), plus its
///         `committeeRoot` / `pkRoot`, so the dry run exercises the full genesis check. Not part of the audited
///         deployment procedure. Run locally: `forge script script/EthL1DryRunCommittee.s.sol --evm-version prague
///         --sig 'run(string)' <out.json>` (needs EIP-2537 in the local EVM).
contract EthL1DryRunCommittee is Script {
    uint256 internal constant R = 0x73eda753299d7d483339d80809a1d80553bda402fffe5bfeffffffff00000001;
    bytes internal constant G1 =
        hex"0000000000000000000000000000000017f1d3a73197d7942695638c4fa9ac0fc3688c4f9774b905a14e3a3f171bac586c55e83ff97a1aeffb3af00adb22c6bb0000000000000000000000000000000008b3f481e3aaa0f1a09e30ed741d8ae4fcf5e095d5d00af600db18cb2c04b3edd03cc744a2888ae40caa232946c5e7e1";

    function _call(address pc, bytes memory input, uint256 outLen) internal view returns (bytes memory r) {
        bool ok;
        (ok, r) = pc.staticcall(input);
        require(ok && r.length == outLen, "dry-run committee: EIP-2537 missing (use --evm-version prague)");
    }

    function _less(bytes memory a, bytes memory b) internal pure returns (bool) {
        for (uint256 i = 0; i < a.length; i++) {
            if (a[i] != b[i]) return uint8(a[i]) < uint8(b[i]);
        }
        return false;
    }

    function run(string calldata out) external {
        uint256 n = 129;
        bytes[] memory pks = new bytes[](n);
        uint256[] memory sks = new uint256[](n);
        bytes[] memory cs = new bytes[](n);
        for (uint256 i = 0; i < n; i++) {
            sks[i] = (uint256(keccak256(abi.encode("NiuMeta dry-run genesis sk (public, test only)", i))) % (R - 1)) + 1;
            pks[i] = _call(address(0x0c), abi.encodePacked(G1, sks[i]), 128);
            cs[i] = EthL1GenesisCommittee.compress(pks[i]);
        }
        for (uint256 i = 1; i < n; i++) {
            for (uint256 j = i; j > 0 && _less(cs[j], cs[j - 1]); j--) {
                (cs[j], cs[j - 1]) = (cs[j - 1], cs[j]);
                (pks[j], pks[j - 1]) = (pks[j - 1], pks[j]);
                (sks[j], sks[j - 1]) = (sks[j - 1], sks[j]);
            }
        }
        bytes32[] memory principals = new bytes32[](n);
        bytes[] memory pops = new bytes[](n);
        for (uint256 i = 0; i < n; i++) {
            principals[i] = keccak256(abi.encode("NiuMeta dry-run principal", i));
            bytes memory h = EthL1GenesisCommittee.hashToG2(
                EthL1GenesisCommittee.popMessage(principals[i]), EthL1GenesisCommittee.POP_DST
            );
            pops[i] = _call(address(0x0e), abi.encodePacked(h, sks[i]), 256);
        }
        bytes32 cr = EthL1GenesisCommittee.committeeRoot(pks);
        bytes32 pr = EthL1GenesisCommittee.pkRoot(pks);
        EthL1GenesisCommittee.check(cr, pr, pks, principals, pops);
        string memory k = "dryRunCommittee";
        vm.serializeBytes32(k, "committeeRoot", cr);
        vm.serializeBytes32(k, "pkRoot", pr);
        vm.serializeBytes(k, "keys", pks);
        vm.serializeBytes32(k, "principals", principals);
        vm.writeJson(vm.serializeBytes(k, "pops", pops), out);
    }
}
