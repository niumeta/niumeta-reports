// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;
import {MIN_DEPOSIT_USDC6} from "./L1VaultMocks.sol";

import {console} from "forge-std/Test.sol";
import {NiuMetaBatchAtm} from "../../src/Ethereum/NiuMetaBatchAtm.sol";
import {NiuMetaL1Vault} from "../../src/Ethereum/NiuMetaL1Vault.sol";
import {BatchAtmBase} from "./BatchAtmBase.sol";
import {
    BatchAtmMockSP1,
    BatchAtmMockRiscZero,
    BatchAtmMockGuardAuthority,
    BatchAtmMockGovernance,
    BatchAtmRealisticUSDCImpl,
    BatchAtmRealisticUSDCProxy
} from "./mocks/BatchAtmMocks.sol";

/// @notice Surface of the vendored SP1VerifierGroth16 v6.1.0 (pragma =0.8.20, cannot be compiled in
///         this 0.8.24 profile; deployed from creation bytecode built with the vendor's own pinned
///         profile — solc 0.8.20, runs 200, no via_ir — from byte-identical vendored sources).
interface SP1Verifier {
    function verifyProof(bytes32 programVKey, bytes calldata publicValues, bytes calldata proofBytes) external view;
    function VERIFIER_HASH() external pure returns (bytes32);
    function VK_ROOT() external pure returns (bytes32);
}

/// @notice Measures verification gas of a verifier from inside a contract (no tx intrinsic).
contract BatchAtmVerifyProbe {
    function measure(address v, bytes32 vkey, bytes calldata pv, bytes calldata proof) external view returns (uint256 g) {
        g = gasleft();
        try SP1Verifier(v).verifyProof(vkey, pv, proof) {} catch {}
        g = g - gasleft();
    }

    /// @dev Same, but reports whether the proof was ACCEPTED (real-fixture runs must be ok).
    function measureOk(address v, bytes32 vkey, bytes calldata pv, bytes calldata proof)
        external
        view
        returns (bool ok, uint256 g)
    {
        g = gasleft();
        try SP1Verifier(v).verifyProof(vkey, pv, proof) {
            ok = true;
        } catch {}
        g = g - gasleft();
    }
}

/// @notice Same probe for the RISC Zero verifier (`IRiscZeroVerifier.verify`, reverts on reject).
contract BatchAtmR0VerifyProbe {
    function measureOk(address v, bytes calldata seal, bytes32 imageId, bytes32 digest)
        external
        view
        returns (bool ok, uint256 g)
    {
        g = gasleft();
        try IRiscZeroVerifierGas(v).verify(seal, imageId, digest) {
            ok = true;
        } catch {}
        g = g - gasleft();
    }
}

interface IRiscZeroVerifierGas {
    function verify(bytes calldata seal, bytes32 imageId, bytes32 journalDigest) external view;
}

/// @notice Gas probes. Run with `--isolate` so each top-level call is its own transaction
///         (21 000 base + calldata + cold access included). Uses the real NiuMetaL1Vault (global withdrawalId nullifier) and the
///         FiatToken-like USDC from P0-C; SP1 is mocked and corrected with the real-verifier delta.
contract BatchAtmGasTest is BatchAtmBase {
    address internal rusdc;
    NiuMetaL1Vault internal rvault;

    function setUp() public override {
        vm.chainId(1);
        vm.warp(1_800_000_000);
        _deployReal(1);
    }

    /// @dev Real NiuMetaL1Vault (P1-A, payout(withdrawalId, to, amount, feeTo, fee) with global
    ///      nullifier) over the FiatToken-like USDC; atm installed via propose → 3 d → execute.

    function _deployReal(uint16 nShards) internal {
        uint256 t0 = _now();
        sp1 = new BatchAtmMockSP1();
        r0 = new BatchAtmMockRiscZero();
        auth = new BatchAtmMockGuardAuthority(M);
        gov = new BatchAtmMockGovernance();
        rusdc = address(new BatchAtmRealisticUSDCProxy(address(new BatchAtmRealisticUSDCImpl())));
        rvault = new NiuMetaL1Vault(rusdc, address(gov), address(auth), address(0), NiuMetaL1Vault.BudgetParams(1e27, 0, 1e27), MIN_DEPOSIT_USDC6);
        NiuMetaBatchAtm.Params memory p = _params();
        p.vault = address(rvault);
        _deployAtm(nShards, p);
        vm.prank(address(gov));
        rvault.proposeAtm(address(atm));
        vm.warp(t0 + 3 days);
        rvault.executeAtm();
        vm.warp(t0); // back to the atm deployment time (anchor age 0)
        address depositor = address(0xD0D0);
        BatchAtmRealisticUSDCImpl(rusdc).mint(depositor, 100_000_000e6);
        vm.startPrank(depositor);
        BatchAtmRealisticUSDCImpl(rusdc).approve(address(rvault), type(uint256).max);
        rvault.deposit(100_000_000e6, bytes32(uint256(1)));
        vm.stopPrank();
    }

    function g() internal view returns (uint256) {
        return vm.lastCallGas().gasTotalUsed;
    }

    // ── submitBatch ──────────────────────────────────────────────────────────

    /// @dev Steady state: previous pending matured ⇒ promote + create new pending (2 transitions/1 SSTORE).
    function test_gas_submitBatch() public {
        uint64 epoch = 2;
        uint64 seq = 1;
        // warm-up: create a first pending so the next submits are the steady "promote + new pending"
        _keepAlive1(0, epoch++);
        uint256[3] memory sizes = [uint256(1), 10, 50];
        for (uint256 r = 0; r < 3; r++) {
            vm.warp(_now() + 6 hours);
            NiuMetaBatchAtm.Leaf[] memory ls = _leaves(sizes[r], 10e6, 1e6, 100 + r);
            (bytes memory pv,) = _batchPv(0, seq, epoch, ls, address(0xC0FFEE));
            NiuMetaBatchAtm.AnchorState memory st = cur[0];
            vm.recordLogs();
            atm.submitBatch("ok", R0OK, pv, st);
            uint256 used = g();
            _absorb(vm.getRecordedLogs());
            console.log("submitBatch promote+newPending, B =", sizes[r], "gas =", used);
            seq++;
            epoch++;
        }
        // join an unmatured pending (no anchor write)
        NiuMetaBatchAtm.Leaf[] memory l2 = _leaves(10, 10e6, 1e6, 200);
        (bytes memory pv2,) = _batchPv(0, seq++, epoch - 1, l2, address(0xC0FFEE));
        NiuMetaBatchAtm.AnchorState memory st2 = cur[0];
        atm.submitBatch("ok", R0OK, pv2, st2);
        console.log("submitBatch join pending (no anchor write), gas =", g());
    }

    // ── keepAlive ────────────────────────────────────────────────────────────

    function test_gas_keepAlive_1shard() public {
        _keepAlive1(0, 2);
        vm.warp(_now() + 6 hours);
        uint16[] memory s = new uint16[](1);
        uint64[] memory e = new uint64[](1);
        e[0] = 3;
        bytes memory pv = _kaPv(s, e);
        NiuMetaBatchAtm.AnchorState[] memory sts = _states(s);
        atm.keepAlive("ok", R0OK, pv, sts);
        console.log("keepAlive 1 shard (promote + new pending), gas =", g(), "pv bytes =", pv.length);
    }

    function test_gas_keepAlive_40shards() public {
        _deployReal(40);
        uint16[] memory s = new uint16[](40);
        uint64[] memory e = new uint64[](40);
        for (uint16 i = 0; i < 40; i++) {
            s[i] = i;
            e[i] = 2;
        }
        _keepAlive(s, e);
        vm.warp(_now() + 6 hours);
        for (uint16 i = 0; i < 40; i++) {
            e[i] = 3;
        }
        bytes memory pv = _kaPv(s, e);
        NiuMetaBatchAtm.AnchorState[] memory sts = _states(s);
        atm.keepAlive("ok", R0OK, pv, sts);
        console.log("keepAlive 40 shards (promote + new pending), gas =", g(), "pv bytes =", pv.length);
    }

    // ── claims ───────────────────────────────────────────────────────────────

    function test_gas_claim() public {
        NiuMetaBatchAtm.Leaf[] memory ls = _leaves(64, 10e6, 1e6, 300);
        ls[2].recipient = ls[1].recipient; // existing-recipient case
        (NiuMetaBatchAtm.BatchMeta memory m, bytes32[][] memory pr) = _submit(0, 1, 1, ls, address(0));
        vm.warp(_now() + 1 hours);
        vm.prank(keeper);
        atm.claim(m, ls[0], 1e6, pr[0]);
        console.log("claim #1 in batch (new bitmap word, new recipient, new keeper), depth 6, gas =", g());
        vm.prank(keeper);
        atm.claim(m, ls[1], 1e6, pr[1]);
        console.log("claim #2 (bitmap word warm-in-storage, new recipient, keeper has balance), gas =", g());
        vm.prank(keeper);
        atm.claim(m, ls[2], 1e6, pr[2]);
        console.log("claim #3 (existing recipient), gas =", g());
        atm.claim(m, ls[3], 0, pr[3]);
        console.log("claim #4 fee 0 (single payout), gas =", g());
    }

    function test_gas_claimMany() public {
        NiuMetaBatchAtm.Leaf[] memory ls = _leaves(64, 10e6, 1e6, 400);
        (NiuMetaBatchAtm.BatchMeta memory m, bytes32[][] memory pr) = _submit(0, 1, 1, ls, address(0));
        vm.warp(_now() + 1 hours);
        // prime: bitmap word + keeper balance exist (steady state)
        vm.prank(keeper);
        atm.claim(m, ls[0], 1e6, pr[0]);
        uint256[4] memory ns = [uint256(1), 10, 20, 50];
        uint256 from = 1;
        uint256 prevN;
        uint256 prevG;
        for (uint256 r = 0; r < 4; r++) {
            uint256 n = ns[r];
            NiuMetaBatchAtm.Leaf[] memory sub = new NiuMetaBatchAtm.Leaf[](n);
            uint256[] memory fees = new uint256[](n);
            for (uint256 k = 0; k < n; k++) {
                sub[k] = ls[from + k];
                fees[k] = 1e6;
            }
            bytes32[] memory flat = _flat(pr, from, n);
            vm.prank(keeper);
            atm.claimMany(m, sub, fees, flat);
            uint256 used = g();
            console.log("claimMany n =", n, "gas =", used);
            if (r > 0) console.log("   marginal per leaf =", (used - prevG) / (n - prevN));
            prevN = n;
            prevG = used;
            from += n;
            if (from + 50 > 64 && r < 3) {
                // refill: new batch for the remaining rounds
                ls = _leaves(64, 10e6, 1e6, 500 + r);
                (m, pr) = _submit(0, uint64(10 + r), 1, ls, address(0));
                vm.warp(_now() + 1 hours);
                vm.prank(keeper);
                atm.claim(m, ls[0], 1e6, pr[0]);
                from = 1;
            }
        }
    }

    // ── real SP1 Groth16 verifier (vendor v6.1.0) ────────────────────────────

    function _fakeGroth16Proof(SP1Verifier v) internal pure returns (bytes memory) {
        // Valid curve points (A=(1,2), B=G2 generator, C=(1,2)) ⇒ every precompile runs in full,
        // pairing returns false at the very end (gas == accepted proof; P0-C method).
        uint256[8] memory pr = [
            uint256(1),
            2,
            11559732032986387107991004021392285783925812861821192530917403151452391805634,
            10857046999023057135944570762232829481370756359578518086990519993285655852781,
            4082367875863433681332203403145435568316851327593401208105741076214120093531,
            8495653923123431417604973247489272438418190587263600148770280649306958101930,
            1,
            2
        ];
        return abi.encodePacked(bytes4(v.VERIFIER_HASH()), abi.encode(uint256(0), uint256(v.VK_ROOT()), uint256(0), pr));
    }

    function test_gas_realGroth16_delta() public {
        bytes memory code = vm.parseBytes(
            vm.readFile("test/Ethereum/mocks/BatchAtmSP1VerifierGroth16_v6.1.0.creation.hex")
        );
        address realAddr;
        assembly {
            realAddr := create(0, add(code, 0x20), mload(code))
        }
        require(realAddr != address(0) && realAddr.code.length > 6000, "deploy");
        SP1Verifier real = SP1Verifier(realAddr);
        BatchAtmVerifyProbe probe = new BatchAtmVerifyProbe();
        NiuMetaBatchAtm.Leaf[] memory ls = _leaves(10, 10e6, 1e6, 600);
        (bytes memory pv,) = _batchPv(0, 1, 2, ls, address(0));
        bytes memory proof = _fakeGroth16Proof(real);
        // SP1 vkeys are BN254 field elements (< r); a raw keccak may exceed r and fail early.
        bytes32 fieldVkey = BATCH_VKEY & bytes32(uint256((1 << 253) - 1));
        uint256 realExec = probe.measure(address(real), fieldVkey, pv, proof);
        uint256 mockExec = probe.measure(address(sp1), BATCH_VKEY, pv, "ok");
        console.log("real Groth16 verifyProof exec gas (480 B pv) =", realExec);
        console.log("mock verifyProof exec gas =", mockExec);
        console.log("delta to add to mock-measured totals =", realExec - mockExec);

        // end-to-end against the real verifier: reverts at the pairing check (last step)
        NiuMetaBatchAtm.Params memory p = _params();
        p.vault = address(rvault);
        p.sp1Verifier = address(real);
        p.batchProgramVKey = fieldVkey;
        _deployAtm(1, p);
        (pv,) = _batchPv(0, 1, 2, ls, address(0));
        NiuMetaBatchAtm.AnchorState memory st = cur[0];
        (bool ok,) = address(atm).call(abi.encodeCall(NiuMetaBatchAtm.submitBatch, (proof, R0OK, pv, st)));
        assertFalse(ok, "fake proof must be rejected by the real verifier");
        console.log("submitBatch with real verifier, gas until pairing rejection =", g());
    }

    // ── real SP1 PLONK verifier (D-18 (b)) ───────────────────────────────────
    //
    // Official sp1-contracts test fixtures (tag v6.1.0, commit 2ac5ecbb…) carry a REAL PLONK and a
    // REAL Groth16 proof for the same program / public values, but they were produced for the
    // v6.0.0 verifiers (src/v6.0.0, different VK constants and VERIFIER_HASH). v6.0.0 → v6.1.0 differ
    // only in VK constants (P1-C §1.2), so the accepted-proof gas below is measured on v6.0.0 and
    // used for v6.1.0. Creation bytecodes: vendor-pinned profile (solc 0.8.20, runs 200, no via_ir).

    bytes32 internal constant FX_VK = 0x004a55ed3c7a07d0233a027278a8b7ff8681ffbd5d1ec4795c18966f6e693090;
    bytes internal constant FX_PV = hex"00000000000000000000000000000000000000000000000000000000000000140000000000000000000000000000000000000000000000000000000000001a6d0000000000000000000000000000000000000000000000000000000000002ac2";
    bytes internal constant FX_PLONK = hex"bb1a6f290000000000000000000000000000000000000000000000000000000000000000008cd56e10c2fe24795cff1e1d1f40d3a324528d315674da45d26afb376e8670000000000000000000000000000000000000000000000000000000000000000006232459bd070942b95a2fd99cf8872eeee49ba7cd7ebe07ec3ef1b4b2a74d91154e14823bfcf0b1fcd5a43df161341594c070ae4d2814a818c262a435b6818815404bf08191a8b3095519798cf76c536f65e264997b59e7f9f554d7b9d24b120887cd80d76b8b56c9261983cae540bfbc77f2aabb5ee16cee0362dfe079bd120940fd1df4048a50b264164a972fc28739dc1365e3dcd3f0fb39a89e5dbf48e22903f07b564d791699df704aeb7fc3a0d196e392eaba115b629a562d7b54daa92f7c08eac11c4a53dff5104825a743418815599bec73b5b516c4a912343ad33a1ba1c600ce5d285d97428833bd6050d5708efc922b15ce7778d675071d5e2c0f0aef2040bd5a16bf81e154b76387192a91362b431311434801774584c4cca5af2f82a5996ddafb7b5bc009ee1c336412a1abcb9de944ec961d65de0f07c3617826dd3d2fab429286a3832f221505ac56cdbdc2dff07337a970b6d45aa542b3952fd4c0d4b57b853c080939eebac4298a3d1dbd19fa28fc2026efd88935bef01f0dfb52cd65b1dde09dd5e7373a63c51e05a58495258a04b6e574e340dfd536df27a4f599643d644fbe36b006881701451d989915930150bad493a796fb3e68e70e9a1f5b75bd42b04f14a2d95d9d66cde2c75c4690ba0f617d00e726074ed370057402391198471c1ec7eef224209b8c50db0dde2bfd87e5aa5aac96524ae22b20154e58f8b39569abed5efd79c54b737ca3326b6275d67c7993a401cd1a1d5e1b8cf196023c29725a2b372fcb7b02579480e58281ddba98dc4d054620dd1c502cb66a9d6e2f0c5dc50e32510c756b0ad319202f34171e69820014d705c3bcea1c72da9b1cce1cf13f273ece3ac7a7ba065d2497132355a2611dc214f8be84170e547a658a424c1413881c8f2e0e29fd52bf6acf111b5074de77b5d2d784b21e2d52532d1394a596a5348281176f0626cb778144643fcd86064e3a2a194d1d6424ca8db14a80f97c3303dfba7f3aabe723fe6b6916310ea271b0ee9ad88669620d99ebe9951836d7a8d672312a87b0b080b9c7d6fb4c952968e3601cbd2d0d60193c344ac7c5c37ac8a0f811ab22817de35f53c4b798b3ee8cb45a172919428a296197d04b2d5f020a80db0ee9b7a0d62f0c0576997960bf24b718a65edd5bd2089afd886e912bef248a89f57e075f5737fe71f57be70fdabb6a55f25f1c092b";
    bytes internal constant FX_GROTH16 = hex"0e78f4db0000000000000000000000000000000000000000000000000000000000000000008cd56e10c2fe24795cff1e1d1f40d3a324528d315674da45d26afb376e867000000000000000000000000000000000000000000000000000000000000000001e2e0ff3f06238b1a0f13c92e9e6dc64bd103006ab92764445220fecc884ac6f2c7c5c82d3914e85262103f1e262b35d8d3c1e513672ef8482861f21241a8618031f773e85f625d0d3dd3f24b5dcc8489de1b12f38921c7fe55bc2b6d9abc6e716ed0979ff2668a4d50b2f2af2d0513a008e21823a93a19ce53287206191b5e71206f6bd7829711609fa90159683133d43d5e7ca12fb42d99bfd84d0961c02282dea228329dc9f774d214eb74f5c583e63035a9e6b7aae3b5c1f9e6b8929deca2d494130d03ce620238c428eb75c605aff699b779d51b21e93065ffda48c7e5b0c188f0e786e474cbf2263fb9fe2b9260fb4b08332b7ab331fc3f4f9b247a393";

    function _create(string memory path) internal returns (address a) {
        bytes memory code = vm.parseBytes(vm.readFile(path));
        assembly {
            a := create(0, add(code, 0x20), mload(code))
        }
        require(a != address(0), "deploy");
    }

    function _calldataGas(bytes memory b) internal pure returns (uint256 g) {
        for (uint256 i = 0; i < b.length; i++) {
            g += b[i] == 0 ? 4 : 16;
        }
    }

    function test_gas_realPlonk_delta() public {
        address plonk60 = _create("test/Ethereum/mocks/BatchAtmSP1VerifierPlonk_v6.0.0.creation.hex");
        address groth60 = _create("test/Ethereum/mocks/BatchAtmSP1VerifierGroth16_v6.0.0.creation.hex");
        address plonk61 = _create("test/Ethereum/mocks/BatchAtmSP1VerifierPlonk_v6.1.0.creation.hex");
        BatchAtmVerifyProbe probe = new BatchAtmVerifyProbe();

        (bool okP, uint256 gP) = probe.measureOk(plonk60, FX_VK, FX_PV, FX_PLONK);
        (bool okG, uint256 gG) = probe.measureOk(groth60, FX_VK, FX_PV, FX_GROTH16);
        assertTrue(okP, "real PLONK proof accepted by v6.0.0 verifier");
        assertTrue(okG, "real Groth16 proof accepted by v6.0.0 verifier");
        // tampered public values must be rejected (the measurement is of a genuine check)
        bytes memory badPv = bytes.concat(FX_PV);
        badPv[31] = bytes1(uint8(badPv[31]) ^ 1);
        (bool okBad,) = probe.measureOk(plonk60, FX_VK, badPv, FX_PLONK);
        assertFalse(okBad, "tampered pv rejected");
        // the v6.1.0 verifier rejects the v6.0.0 fixture (selector = VERIFIER_HASH prefix differs)
        (bool ok61,) = probe.measureOk(plonk61, FX_VK, FX_PV, FX_PLONK);
        assertFalse(ok61, "v6.1.0 must not accept a v6.0.0 proof");
        assertTrue(SP1Verifier(plonk61).VERIFIER_HASH() != SP1Verifier(plonk60).VERIFIER_HASH());

        // mock verify with the atm's 480 B batch pv (what the mock-measured submitBatch contains)
        NiuMetaBatchAtm.Leaf[] memory ls = _leaves(10, 10e6, 1e6, 700);
        (bytes memory pv,) = _batchPv(0, 1, 2, ls, address(0));
        uint256 mockExec = probe.measure(address(sp1), BATCH_VKEY, pv, "ok");
        // sha256 of 480 B vs 96 B pv inside the real verifier: +12 gas / word (+ copy), measured on
        // the mock-free precompile directly
        uint256 shaDelta = _shaGas(480) - _shaGas(96);

        console.log("real PLONK  verifyProof exec gas (v6.0.0, fixture, 96 B pv) =", gP);
        console.log("real Groth16 verifyProof exec gas (v6.0.0, fixture, 96 B pv) =", gG);
        console.log("PLONK - Groth16 exec =", gP - gG);
        console.log("runtime size PLONK v6.0.0 / v6.1.0 =", plonk60.code.length, plonk61.code.length);
        console.log("runtime size Groth16 v6.0.0 =", groth60.code.length);
        console.log("proof bytes PLONK / Groth16 =", FX_PLONK.length, FX_GROTH16.length);
        console.log("calldata gas PLONK proof / Groth16 proof =", _calldataGas(FX_PLONK), _calldataGas(FX_GROTH16));
        console.log("mock verify exec (480 B pv) =", mockExec);
        console.log("sha256 pv-length delta 480 B vs 96 B =", shaDelta);
        uint256 plonkDelta = gP + shaDelta - mockExec + _calldataGas(FX_PLONK) - _calldataGas(bytes("ok"));
        uint256 grothDelta = gG + shaDelta - mockExec + _calldataGas(FX_GROTH16) - _calldataGas(bytes("ok"));
        console.log("delta to add to mock submitBatch / keepAlive (PLONK, incl. proof calldata) =", plonkDelta);
        console.log("delta to add to mock submitBatch / keepAlive (Groth16, incl. proof calldata) =", grothDelta);
    }

    // ── real RISC Zero Groth16 verifier (D-26; item 9 of the 2026-11-10 rulings: D-16 recompute) ──
    //
    // REAL succinct→Groth16 seal of the outbound batch guest (P3-C §4.2, golden case batch_b1_h0,
    // fixtures/realproof, read-only here) against `RiscZeroGroth16Verifier` built from the vendored
    // source (runtime byte-identical to mainnet 0x8c915b50…aB3b, 3.1.0). The verifier only sees
    // sha256(pv), so its cost does not depend on the pv length; the atm's own sha256(pv) is already
    // in the mock-measured totals.
    function test_gas_realRiscZero_delta() public {
        address real = _create("test/Ethereum/mocks/RiscZeroGroth16Verifier_v3.1.0.creation.hex");
        BatchAtmR0VerifyProbe probe = new BatchAtmR0VerifyProbe();
        string memory d = "test/Ethereum/fixtures/realproof";
        bytes memory seal = vm.parseBytes(vm.readLine(string.concat(d, "/batch_b1_h0.r0seal.hex")));
        bytes32 image = vm.parseBytes32(vm.readLine(string.concat(d, "/r0_image_id.txt")));
        bytes32 digest = sha256(vm.parseBytes(vm.readLine("test/Ethereum/fixtures/guest/batch_b1_h0.pv.hex")));
        (bool ok, uint256 gReal) = probe.measureOk(real, seal, image, digest);
        assertTrue(ok, "real RISC Zero Groth16 seal accepted");
        (bool okBad,) = probe.measureOk(real, seal, image, bytes32(uint256(digest) ^ 1));
        assertFalse(okBad, "other journal digest rejected");
        // mock with the atm's 480 B batch pv (what the mock-measured submitBatch / keepAlive contain)
        NiuMetaBatchAtm.Leaf[] memory ls = _leaves(10, 10e6, 1e6, 700);
        (bytes memory pv,) = _batchPv(0, 1, 2, ls, address(0));
        r0.approve(BATCH_IMAGE, pv);
        (bool okM, uint256 gMock) = probe.measureOk(address(r0), R0OK, BATCH_IMAGE, sha256(pv));
        assertTrue(okM, "mock accepts");
        uint256 r0Delta = gReal - gMock + _calldataGas(seal) - _calldataGas(R0OK);
        console.log("real RISC Zero Groth16 verify exec gas =", gReal);
        console.log("mock RISC Zero verify exec gas =", gMock);
        console.log("seal bytes / calldata gas =", seal.length, _calldataGas(seal));
        console.log("delta to add to mock submitBatch / keepAlive (RISC Zero, incl. seal calldata) =", r0Delta);
        console.log("mock-measured batch pv bytes =", pv.length);

        // REAL SP1 PLONK v6.1.0 proof of the same case (fixtures/realproof, produced on the reproducible
        // ELF; measured here through the probe so no test-contract storage reads are counted)
        string memory pp = string.concat(d, "/batch_b1_h0.plonk.hex");
        if (!vm.exists(pp)) return;
        address plonk61 = _create("test/Ethereum/mocks/BatchAtmSP1VerifierPlonk_v6.1.0.creation.hex");
        BatchAtmVerifyProbe sp1Probe = new BatchAtmVerifyProbe();
        bytes memory goldenPv = vm.parseBytes(vm.trim(vm.readFile("test/Ethereum/fixtures/guest/batch_b1_h0.pv.hex")));
        bytes memory plonkProof = vm.parseBytes(string.concat("0x", vm.trim(vm.readFile(pp))));
        bytes32 vkey = vm.parseBytes32(vm.readLine(string.concat(d, "/sp1_vkey.txt")));
        (bool okP, uint256 gP) = sp1Probe.measureOk(plonk61, vkey, goldenPv, plonkProof);
        assertTrue(okP, "real SP1 PLONK v6.1.0 proof accepted");
        sp1.approve(BATCH_VKEY, pv);
        (bool okPm, uint256 gPm) = sp1Probe.measureOk(address(sp1), BATCH_VKEY, pv, "ok");
        assertTrue(okPm, "mock accepts");
        console.log("real SP1 PLONK v6.1.0 verifyProof exec gas (golden pv bytes) =", gP, goldenPv.length);
        console.log("mock SP1 verifyProof exec gas =", gPm);
        console.log("PLONK proof bytes / calldata gas =", plonkProof.length, _calldataGas(plonkProof));
        console.log(
            "delta to add to mock submitBatch / keepAlive (SP1 PLONK v6.1.0 real, incl. proof calldata) =",
            gP - gPm + _calldataGas(plonkProof) - _calldataGas(bytes("ok"))
        );
    }

    function _shaGas(uint256 len) internal view returns (uint256 g) {
        bytes memory b = new bytes(len);
        g = gasleft();
        sha256(b);
        g = g - gasleft();
    }
}
