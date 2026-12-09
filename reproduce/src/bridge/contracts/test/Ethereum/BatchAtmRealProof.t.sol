// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {Test} from "forge-std/Test.sol";
import {ISP1Verifier} from "../../src/verifiers/ISP1Verifier.sol";
import {IRiscZeroVerifier} from "../../src/verifiers/IRiscZeroVerifier.sol";

/// P3-C proof-path check: REAL proofs of the outbound withdrawal-batch guest (circuit 0xE1, golden
/// case `batch_b1_h0`) from the reproducible (docker) ELFs, verified by the REAL Ethereum verifiers
/// whose creation code is byte-identical to the official mainnet deployments
/// (`script/verify_eth_l1_verifier_bytecode.sh`):
///   - SP1 6.10.0 PLONK (circuit v6.1.0) → `SP1VerifierPlonk` v6.1.0 (mainnet 0xc3c6dDDA…AF2A);
///   - RISC Zero 3.1.0 succinct → Groth16 → `RiscZeroGroth16Verifier` 3.1.0, selector 0xe71e6620
///     (mainnet 0x8c915b50…aB3b; GHSA-g6qg-9j8p-7j87 / GHSA-mm6c-35cm-g4x2 fixed circuits + 2026-10-20.1 setup).
/// These are exactly the two calls `NiuMetaBatchAtm._verifyBoth` makes. The public values must be
/// byte-identical to the golden vector the atm golden test feeds through `submitBatch`.
/// Fixtures: `test/Ethereum/fixtures/realproof/` (produced by `niumeta-eth-batch-host prove … plonk`
/// and `niumeta-eth-r0-host prove-groth16`, see P3-C doc).
contract BatchAtmRealProofTest is Test {
    string constant dir = "test/Ethereum/fixtures/realproof";

    ISP1Verifier sp1;
    IRiscZeroVerifier r0;
    bytes32 vkey;
    bytes32 imageId;
    bytes pv;
    bytes plonkProof;
    bytes seal;

    function setUp() public {
        sp1 = ISP1Verifier(_create("test/Ethereum/mocks/BatchAtmSP1VerifierPlonk_v6.1.0.creation.hex"));
        r0 = IRiscZeroVerifier(_create("test/Ethereum/mocks/RiscZeroGroth16Verifier_v3.1.0.creation.hex"));
        vkey = vm.parseBytes32(vm.readLine(string.concat(dir, "/sp1_vkey.txt")));
        imageId = vm.parseBytes32(vm.readLine(string.concat(dir, "/r0_image_id.txt")));
        pv = vm.parseBytes(vm.readLine("test/Ethereum/fixtures/guest/batch_b1_h0.pv.hex"));
        seal = vm.parseBytes(vm.readLine(string.concat(dir, "/batch_b1_h0.r0seal.hex")));
        // SP1 6.10.0 PLONK (circuit v6.1.0) of the same case, proven with native gnark on a rented
        // 34-core / 342 GiB box (the dev box OOMs on the docker gnark wrap); see P3-C doc §4.1.
        plonkProof = vm.parseBytes(vm.readLine(string.concat(dir, "/batch_b1_h0.plonk.hex")));
    }

    function test_r0_journal_equals_golden_pv() public view {
        assertEq(pv.length, 736, "pv length (v3: 23 words)");
        assertEq(
            sha256(vm.parseBytes(vm.readLine(string.concat(dir, "/batch_b1_h0.r0journal.hex")))),
            sha256(pv),
            "RISC Zero journal == SP1 public values (D-26)"
        );
    }

    function test_realSp1Plonk_verifies() public {
        uint256 g = gasleft();
        sp1.verifyProof(vkey, pv, plonkProof);
        emit log_named_uint("SP1 PLONK verifyProof gas", g - gasleft());
    }

    function test_realRiscZeroGroth16_verifies() public {
        uint256 g = gasleft();
        r0.verify(seal, imageId, sha256(pv));
        emit log_named_uint("RISC Zero Groth16 verify gas", g - gasleft());
    }

    function test_realSp1Plonk_rejectsFlippedPv() public {
        bytes memory bad = bytes.concat(pv);
        bad[100] = bad[100] ^ 0x01;
        vm.expectRevert();
        sp1.verifyProof(vkey, bad, plonkProof);
    }

    function test_realSp1Plonk_rejectsOtherVkey() public {
        vm.expectRevert();
        sp1.verifyProof(bytes32(uint256(vkey) ^ 1), pv, plonkProof);
    }

    function test_realRiscZero_rejectsFlippedPv() public {
        bytes memory bad = bytes.concat(pv);
        bad[100] = bad[100] ^ 0x01;
        bytes32 d = sha256(bad); // before expectRevert: sha256 is a precompile call
        vm.expectRevert();
        r0.verify(seal, imageId, d);
    }

    function test_realRiscZero_rejectsOtherImageId() public {
        bytes32 d = sha256(pv);
        vm.expectRevert();
        r0.verify(seal, bytes32(uint256(imageId) ^ 1), d);
    }

    function test_realRiscZero_rejectsFlippedSeal() public {
        bytes memory bad = bytes.concat(seal);
        bad[40] = bad[40] ^ 0x01;
        bytes32 d = sha256(pv);
        vm.expectRevert();
        r0.verify(bad, imageId, d);
    }

    // ── GHSA-g6qg-9j8p-7j87 / GHSA-mm6c-35cm-g4x2 (ZKETH 2026-11-17) ───────────────────────────────
    // The fixed verifier is risc0-ethereum 3.1.0, selector 0xe71e6620. The legacy fixture is the REAL seal of the
    // same golden case proven with risc0-zkvm 3.0.6 (recursion 4.0.5, 2025-04-03 setup) for the 3.0.x guest image
    // id `0xd005a2c3…956f` — it was accepted by the pre-fix 3.0.0 verifier (selector 0x73c457ba, mainnet
    // 0x2a098988…a84D) and must be refused by the fixed one, under either image id and even with its selector
    // rewritten to the fixed verifier's.
    bytes4 constant FIXED_SELECTOR = 0xe71e6620;
    bytes4 constant LEGACY_SELECTOR_3_0_0 = 0x73c457ba;

    function test_fixedVerifier_selector_and_controlIds() public view {
        assertEq(IRiscZeroSelectableView(address(r0)).SELECTOR(), FIXED_SELECTOR, "verifier selector");
        assertEq(bytes4(seal), FIXED_SELECTOR, "3.1.0 seal selector");
        assertEq(IRiscZeroSelectableView(address(r0)).BN254_CONTROL_ID(), CONTROL_BN254_3_1_0, "BN254 control id");
        assertEq(
            keccak256(bytes(IRiscZeroSelectableView(address(r0)).VERSION())), keccak256("3.1.0"), "VERSION 3.1.0"
        );
    }

    bytes32 constant CONTROL_BN254_3_1_0 = 0x0ac2eaf9d5ae64ffb75c4747fde32456e9ee6db3b32350cb2a0614ba91d081de;

    function test_legacyR0_3_0_6_seal_rejected() public {
        bytes memory legacy = vm.parseBytes(vm.readLine(string.concat(dir, "/batch_b1_h0.r0seal.legacy_r0_3.0.6.hex")));
        bytes32 legacyImage = vm.parseBytes32(vm.readLine(string.concat(dir, "/r0_image_id.legacy_r0_3.0.6.txt")));
        assertEq(bytes4(legacy), LEGACY_SELECTOR_3_0_0, "legacy fixture is a 3.0.0-verifier seal");
        assertTrue(legacyImage != imageId, "guest image id changed with the toolchain");
        bytes32 d = sha256(pv);
        // as produced (selector 0x73c457ba): SelectorMismatch, under the old and the new image id
        vm.expectRevert();
        r0.verify(legacy, legacyImage, d);
        vm.expectRevert();
        r0.verify(legacy, imageId, d);
        // selector rewritten to 0xe71e6620: reaches the pairing check against the 3.1.0 control root /
        // BN254 control id / 2026-10-20.1 verifying key and fails there
        bytes memory relabeled = bytes.concat(legacy);
        relabeled[0] = FIXED_SELECTOR[0];
        relabeled[1] = FIXED_SELECTOR[1];
        relabeled[2] = FIXED_SELECTOR[2];
        relabeled[3] = FIXED_SELECTOR[3];
        vm.expectRevert();
        r0.verify(relabeled, legacyImage, d);
        vm.expectRevert();
        r0.verify(relabeled, imageId, d);
    }

    /// @dev Exactly `NiuMetaBatchAtm._verifyBoth`: the same public values under both zkVMs.
    function test_bothProofs_samePv() public view {
        sp1.verifyProof(vkey, pv, plonkProof);
        r0.verify(seal, imageId, sha256(pv));
    }

    function _create(string memory path) internal returns (address a) {
        bytes memory code = vm.parseBytes(vm.readFile(path));
        assembly ("memory-safe") {
            a := create(0, add(code, 0x20), mload(code))
        }
        require(a != address(0), "deploy");
    }
}

/// @dev Read-only view of the extra public getters of risc0-ethereum `RiscZeroGroth16Verifier`.
interface IRiscZeroSelectableView {
    function SELECTOR() external view returns (bytes4);
    function BN254_CONTROL_ID() external view returns (bytes32);
    function VERSION() external view returns (string memory);
}
