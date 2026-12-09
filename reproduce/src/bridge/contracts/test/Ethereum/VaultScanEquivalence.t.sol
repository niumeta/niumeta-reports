// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {NiuMetaL1Vault} from "../../src/Ethereum/NiuMetaL1Vault.sol";
import {L1VaultBase} from "./L1VaultBase.sol";
import {L1VaultMockVerifier} from "./L1VaultMocks.sol";
import {L1VaultMockAtmCfg} from "./L1VaultC1.t.sol";

/// @notice The vault's structural scan BEFORE audit H-1 (2026-11-11), copied verbatim from
///         `NiuMetaL1Vault._hasReachable` at commit 0f593f4a5 — the reference the new single-sweep
///         `_reachableOps` must reproduce exactly.
contract PreH1ScanReference {
    function hasReachable(address a, uint256 forbidden) external view returns (bool found) {
        assembly ("memory-safe") {
            let size := extcodesize(a)
            let ptr := mload(0x40)
            extcodecopy(a, ptr, 0, size)
            let end := add(ptr, size)
            let reachable := 1
            for { let i := ptr } lt(i, end) { i := add(i, 1) } {
                let op := byte(0, mload(i))
                if eq(op, 0x5b) { reachable := 1 }
                if and(reachable, and(shr(op, forbidden), 1)) {
                    found := 1
                    break
                }
                switch op
                case 0x00 { reachable := 0 }
                case 0x56 { reachable := 0 }
                case 0xf3 { reachable := 0 }
                case 0xfd { reachable := 0 }
                case 0xfe { reachable := 0 }
                case 0xff { reachable := 0 }
                default {
                    // PUSH1..PUSH32 (0x60..0x7f): skip immediate bytes
                    if and(gt(op, 0x5f), lt(op, 0x80)) { i := add(i, sub(op, 0x5f)) }
                }
            }
        }
    }
}

/// @notice H-1 equivalence: for any verifier bytecode, the vault's accept / reject decision (and error) with the
///         new single-sweep, branch-free scanner equals the decision the pre-H-1 scanner would have made, in the
///         pre-H-1 check order (atm-set on atm, sp1, r0 ⇒ `L1V_ForbiddenOpcode`; 7702 designator ⇒
///         `L1V_DelegatedAccount`; verifier-set on sp1, r0 ⇒ `L1V_VerifierNotStateless`). The candidate code is
///         etched at the RISC Zero verifier position of a configurable atm; the SP1 position holds a plain
///         verifier stand-in. Covered: hand-written adversarial cases (opcode bytes inside PUSH data, truncated
///         PUSH at the end, JUMPDEST after every terminator, PUSH0, 7702 designators), every bytecode the repo
///         pins (mainnet bare verifiers and wrappers, our own contracts), random bytes and structured random
///         programs (fuzz).
contract VaultScanEquivalenceTest is L1VaultBase {
    uint256 internal constant ATM_F = (1 << 0xf4) | (1 << 0xf2) | (1 << 0xff);
    uint256 internal constant VER_F =
        ATM_F | (1 << 0x54) | (1 << 0x55) | (1 << 0x5c) | (1 << 0x5d) | (1 << 0xf0) | (1 << 0xf5);
    address internal constant PROBE = address(0xC0de0000000000000000000000000000000C0dE1);

    PreH1ScanReference internal ref;
    L1VaultMockAtmCfg internal cfg;
    address internal v1;
    uint256 internal cases;

    function setUp() public override {
        super.setUp();
        ref = new PreH1ScanReference();
        v1 = address(new L1VaultMockVerifier(1));
        cfg = new L1VaultMockAtmCfg(address(vault), address(auth), v1, PROBE);
    }

    function _delegated(bytes memory c) internal pure returns (bool) {
        return c.length == 23 && c[0] == 0xef && c[1] == 0x01 && c[2] == 0x00;
    }

    /// @dev Decision of the pre-H-1 vault for `code` at the r0 position (0 = installable).
    function _expected(bytes memory code) internal view returns (bytes4) {
        if (
            ref.hasReachable(address(cfg), ATM_F) || ref.hasReachable(v1, ATM_F) || ref.hasReachable(PROBE, ATM_F)
        ) return NiuMetaL1Vault.L1V_ForbiddenOpcode.selector;
        if (_delegated(code)) return NiuMetaL1Vault.L1V_DelegatedAccount.selector;
        if (ref.hasReachable(v1, VER_F) || ref.hasReachable(PROBE, VER_F)) {
            return NiuMetaL1Vault.L1V_VerifierNotStateless.selector;
        }
        if (ref.hasReachable(cfg.pvCodec(), VER_F)) return NiuMetaL1Vault.L1V_VerifierNotStateless.selector;
        return bytes4(0);
    }

    function _check(bytes memory code) internal {
        if (code.length == 0) code = hex"00";
        // 0xEF-prefixed code other than a 23-byte EIP-7702 designator cannot exist on chain (EIP-3541) and
        // the test EVM refuses to etch it
        if (code[0] == 0xef && !_delegated(code)) return;
        vm.etch(PROBE, code);
        bytes4 want = _expected(code);
        bytes4 got;
        try vault.atmConfigHash(address(cfg)) returns (bytes32) {
            got = bytes4(0);
        } catch (bytes memory e) {
            got = bytes4(e);
        }
        assertEq(got, want, "scan decision differs from the pre-H-1 scanner");
        cases++;
    }

    function _fixture(string memory f) internal view returns (bytes memory) {
        return vm.parseBytes(vm.readFile(string.concat("test/Ethereum/mocks/mainnet/", f)));
    }

    function test_h1_adversarial_handwritten() public {
        bytes[] memory c = new bytes[](40);
        uint256 k;
        c[k++] = hex"60f4"; // PUSH1 0xf4: data, not an opcode
        c[k++] = hex"7ff4f4f4f4f4f4f4f4f4f4f4f4f4f4f4f4f4f4f4f4f4f4f4f4f4f4f4f4f4f4f4f4f4"; // PUSH32 of DELEGATECALL bytes
        c[k++] = hex"7f5b5b5b5b5b5b5b5b5b5b5b5b5b5b5b5b5b5b5b5b5b5b5b5b5b5b5b5b5b5b5b5b5bf4"; // JUMPDESTs as data, then real DELEGATECALL
        c[k++] = hex"00f4"; // unreachable after STOP
        c[k++] = hex"005bf4"; // JUMPDEST revives
        c[k++] = hex"00605bf4"; // after STOP: PUSH1 0x5b (data) then unreachable DELEGATECALL
        c[k++] = hex"0060f45bf4"; // data f4, then JUMPDEST + real f4
        c[k++] = hex"61f4"; // PUSH2 truncated at the end
        c[k++] = hex"5b7ff4"; // PUSH32 truncated at the end
        c[k++] = hex"6100f4"; // PUSH2 0x00f4 complete
        c[k++] = hex"610054"; // PUSH2 0x0054
        c[k++] = hex"6154"; // truncated PUSH2 hiding SLOAD
        c[k++] = hex"54"; // SLOAD reachable
        c[k++] = hex"f4"; // DELEGATECALL reachable
        c[k++] = hex"ff"; // SELFDESTRUCT (terminator itself is reachable)
        c[k++] = hex"fe5b54"; // INVALID, JUMPDEST, SLOAD
        c[k++] = hex"fd54"; // REVERT then SLOAD (unreachable)
        c[k++] = hex"f354"; // RETURN then SLOAD
        c[k++] = hex"5654"; // JUMP then SLOAD
        c[k++] = hex"56605b54"; // JUMP, PUSH1 0x5b (data), SLOAD unreachable
        c[k++] = hex"5ff4"; // PUSH0 has no immediate: DELEGATECALL reachable
        c[k++] = hex"5f54"; // PUSH0, SLOAD
        c[k++] = hex"5c"; // TLOAD
        c[k++] = hex"5d"; // TSTORE
        c[k++] = hex"f0"; // CREATE
        c[k++] = hex"f5"; // CREATE2
        c[k++] = hex"f2"; // CALLCODE
        c[k++] = hex"fa"; // STATICCALL allowed
        c[k++] = hex"5e"; // MCOPY allowed
        c[k++] = hex"ef01001111111111111111111111111111111111111111"; // 7702 designator (no JUMPDEST in addr)
        c[k++] = hex"ef0100aaaa5bf4aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"; // 7702 designator whose addr hides 5b f4
        c[k++] = hex"ef0100111111111111111111111111111111115b545454"; // designator-shaped, addr hides 5b 54
        c[k++] = hex"00fe5bf35b"; // terminators / JUMPDESTs only
        c[k++] = hex"7f00000000000000000000000000000000000000000000000000000000000000005b54";
        c[k++] = hex"5b5b5b5b";
        c[k++] = hex"60006000fd5b60016002f4"; // revert path, then a JUMPDEST block with DELEGATECALL
        c[k++] = hex"6000ff5b54"; // SELFDESTRUCT then JUMPDEST + SLOAD
        c[k++] = hex"7e" hex"5b5b5b5b5b5b5b5b5b5b5b5b5b5b5b5b5b5b5b5b5b5b5b5b5b5b5b5b5b5b5b" hex"54"; // PUSH31
        c[k++] = hex"a0a1a2a3a4f6f7f8f9fbfc0c0d0e0f1e1f2122232425"; // undefined / misc opcodes
        for (uint256 i = 0; i < k; i++) {
            _check(c[i]);
        }
        assertEq(cases, k, "every case etched and compared");
    }

    function test_h1_pinnedBytecodes() public {
        string[7] memory fx = [
            "SP1VerifierPlonk_v6.1.0_0xc3c6dDDA.runtime.hex",
            "RiscZeroGroth16Verifier_0x8c915b50.runtime.hex",
            "SP1VerifierGroth16_v6.1.0_0xb69f2584.runtime.hex",
            "RiscZeroVerifierRouter_0x8EaB2D97.runtime.hex",
            "RiscZeroVerifierEmergencyStop_0x5144A37e.runtime.hex",
            "SP1VerifierGatewayPlonk_0x3B604117.runtime.hex",
            "SP1VerifierGatewayGroth16_0x397A5f7f.runtime.hex"
        ];
        for (uint256 i = 0; i < fx.length; i++) {
            _check(_fixture(fx[i]));
        }
        _check(address(vault).code);
        _check(address(cfg).code);
        _check(cfg.pvCodec().code);
        _check(address(auth).code);
        _check(address(usdc).code);
        _check(address(ref).code);
        // official bare verifiers are installable (sanity: the differential is not vacuous)
        vm.etch(PROBE, _fixture(fx[1]));
        vault.atmConfigHash(address(cfg));
    }

    /// forge-config: default.fuzz.runs = 4096
    function testFuzz_h1_randomBytes(bytes memory code) public {
        _check(code);
    }

    /// @dev Structured random programs: tokens drawn from terminators, JUMPDEST, PUSH0..PUSH32 (data biased
    ///      towards opcode bytes 0x5b / forbidden), forbidden opcodes and neutral opcodes; optional truncated PUSH.
    /// forge-config: default.fuzz.runs = 4096
    function testFuzz_h1_structuredPrograms(uint256 seed, uint8 len, bool truncate) public {
        bytes1[16] memory hot = [
            bytes1(0x5b), 0xf4, 0xf2, 0xff, 0x54, 0x55, 0x5c, 0x5d, 0xf0, 0xf5, 0x00, 0x56, 0xf3, 0xfd, 0xfe, 0x5f
        ];
        bytes memory code;
        uint256 n = uint256(len) % 96 + 1;
        for (uint256 t = 0; t < n; t++) {
            uint256 r = uint256(keccak256(abi.encode(seed, t)));
            uint256 kind = r % 8;
            if (kind < 3) {
                code = bytes.concat(code, hot[(r >> 8) % 16]);
            } else if (kind < 5) {
                uint256 w = (r >> 8) % 33; // PUSH0..PUSH32
                code = bytes.concat(code, bytes1(uint8(0x5f + w)));
                for (uint256 j = 0; j < w; j++) {
                    uint256 b = uint256(keccak256(abi.encode(r, j)));
                    code = bytes.concat(code, b % 2 == 0 ? hot[(b >> 8) % 16] : bytes1(uint8(b >> 16)));
                }
            } else {
                code = bytes.concat(code, bytes1(uint8(r >> 8)));
            }
        }
        if (truncate) {
            uint256 w = seed % 32 + 1;
            code = bytes.concat(code, bytes1(uint8(0x5f + w)));
            uint256 have = (seed >> 8) % w; // fewer immediate bytes than PUSH-w needs
            for (uint256 j = 0; j < have; j++) {
                code = bytes.concat(code, hot[(seed >> (16 + j)) % 16]);
            }
        }
        _check(code);
    }
}
