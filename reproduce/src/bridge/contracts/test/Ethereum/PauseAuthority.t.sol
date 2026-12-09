// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;
import {MIN_DEPOSIT_USDC6} from "./L1VaultMocks.sol";

import {AnchorCodecHarness} from "./mocks/AnchorCodecHarness.sol";
import {NiuMetaBatchAtmLens} from "../../src/Ethereum/NiuMetaBatchAtmLens.sol";
import {Test, Vm} from "forge-std/Test.sol";
import {NiuMetaPauseAuthority} from "../../src/Ethereum/NiuMetaPauseAuthority.sol";
import {NiuMetaBatchAtm} from "../../src/Ethereum/NiuMetaBatchAtm.sol";
import {NiuMetaL1Vault} from "../../src/Ethereum/NiuMetaL1Vault.sol";
import {BatchAtmMockSP1, BatchAtmMockRiscZero, BatchAtmMockGovernance} from "./mocks/BatchAtmMocks.sol";
import {L1VaultMockFiatToken} from "./L1VaultMocks.sol";

// ─────────────────────────────────────────────────────────────────────────────
// EIP-2537 stand-ins for the default (cancun) profile. Under `--evm-version prague` the real
// precompiles answer instead and the suite runs the real BLS12-381 path (see `real`).
// They model only what the authority relies on: fixed output sizes and a pairing that accepts
// exactly sig == F(aggPk ‖ H(m)), so control flow (threshold, membership, replay, expiry, bad
// signature) is fully exercised without curve arithmetic.
// ─────────────────────────────────────────────────────────────────────────────

library MockExpand {
    function expand(bytes32 seed, uint256 words) internal pure returns (bytes memory o) {
        for (uint256 i = 0; i < words; i++) {
            o = abi.encodePacked(o, keccak256(abi.encode(seed, i)));
        }
    }
}

contract MockG1Add {
    fallback(bytes calldata i) external returns (bytes memory) {
        require(i.length == 256, "g1add len");
        return MockExpand.expand(keccak256(abi.encodePacked("g1add", i)), 4);
    }
}

contract MockG2Add {
    fallback(bytes calldata i) external returns (bytes memory) {
        require(i.length == 512, "g2add len");
        return MockExpand.expand(keccak256(abi.encodePacked("g2add", i)), 8);
    }
}

contract MockMapFp2 {
    fallback(bytes calldata i) external returns (bytes memory) {
        require(i.length == 128, "map len");
        return MockExpand.expand(keccak256(abi.encodePacked("map", i)), 8);
    }
}

contract MockPairing {
    fallback(bytes calldata i) external returns (bytes memory) {
        require(i.length == 768, "pairing len");
        bytes memory want = MockExpand.expand(keccak256(i[0:384]), 8);
        return abi.encode(keccak256(i[512:768]) == keccak256(want) ? uint256(1) : uint256(0));
    }
}

/// @notice Exposes the membership + pairing internals for known-answer tests (blst vectors).
contract PauseAuthorityHarness is NiuMetaPauseAuthority {
    function aggregateAndVerify(uint256 signers, bytes memory pks, bytes32[] memory others, bytes32 m, bytes memory sig)
        external
        view
        returns (bool)
    {
        (bytes memory agg,) = _openAndAggregate(signers, pks, others);
        return _pairingOk(agg, hashToG2(m), sig);
    }

    function aggregateOnly(uint256 signers, bytes memory pks, bytes32[] memory others)
        external
        view
        returns (bytes memory agg, bytes32 root)
    {
        return _openAndAggregate(signers, pks, others);
    }
}

contract PauseAuthorityTest is Test {
    AnchorCodecHarness internal codec = new AnchorCodecHarness();
    NiuMetaBatchAtmLens internal lens = new NiuMetaBatchAtmLens();
    NiuMetaPauseAuthority internal auth;
    PauseAuthorityHarness internal harness;
    NiuMetaBatchAtm internal atm;
    NiuMetaL1Vault internal vault;
    BatchAtmMockSP1 internal sp1;
    BatchAtmMockRiscZero internal r0;
    BatchAtmMockGovernance internal gov;
    L1VaultMockFiatToken internal usdc;
    bool internal real;
    uint256 internal deployTime;

    uint256 internal constant R = 0x73eda753299d7d483339d80809a1d80553bda402fffe5bfeffffffff00000001;
    bytes32 internal constant H0 = 0x0d0088f51cbff34d258dd3db21a5d66bb23ba5c279c2895fb39869507b587b12;
    bytes16 internal constant H1 = 0x0f55ffff58a9ffffdcff7fffffffd555;
    bytes internal constant G1 =
        hex"0000000000000000000000000000000017f1d3a73197d7942695638c4fa9ac0fc3688c4f9774b905a14e3a3f171bac586c55e83ff97a1aeffb3af00adb22c6bb0000000000000000000000000000000008b3f481e3aaa0f1a09e30ed741d8ae4fcf5e095d5d00af600db18cb2c04b3edd03cc744a2888ae40caa232946c5e7e1";

    struct Committee {
        bytes keys; // 129 × 48, ascending (committeeRoot preimage; the authority no longer reads it)
        bytes[] pks; // uncompressed EIP-2537, same order
        uint256[] sks; // real mode only
        bytes32 root; // committeeRoot stand-in
        bytes32 pkRoot; // P3-A §10.2 keccak Merkle root
        bytes32[] leaves;
    }

    Committee internal cA; // shard 0
    Committee internal cB; // shard 1
    Committee internal cDup; // shard 2 (independent third committee)
    mapping(uint16 => NiuMetaBatchAtm.Endpoint) internal ends;
    mapping(uint16 => NiuMetaBatchAtm.AnchorState) internal sts;

    function setUp() public {
        vm.chainId(1);
        vm.warp(1_800_000_000);
        (bool ok, bytes memory r) = address(0x0b).staticcall(abi.encodePacked(G1, G1));
        real = ok && r.length == 128;
        if (!real) {
            // L-3 (audit 2026-11-11): the Prague / release-gate run must not fall back to stand-ins
            require(!vm.envOr("NIUMETA_REQUIRE_EIP2537", false), "EIP-2537 required: run with --evm-version prague");
            vm.etch(address(0x0b), address(new MockG1Add()).code);
            vm.etch(address(0x0d), address(new MockG2Add()).code);
            vm.etch(address(0x0f), address(new MockPairing()).code);
            vm.etch(address(0x11), address(new MockMapFp2()).code);
        }
        auth = new NiuMetaPauseAuthority();
        harness = new PauseAuthorityHarness();
        _committee(cA, 1);
        _committee(cB, 2);
        _committee(cDup, 3);

        sp1 = new BatchAtmMockSP1();
        r0 = new BatchAtmMockRiscZero();
        gov = new BatchAtmMockGovernance();
        usdc = new L1VaultMockFiatToken();
        uint16[] memory shards = new uint16[](3);
        NiuMetaBatchAtm.Endpoint[] memory es = new NiuMetaBatchAtm.Endpoint[](3);
        bytes32[3] memory roots = [cA.root, cB.root, cDup.root];
        bytes32[3] memory pkRoots = [cA.pkRoot, cB.pkRoot, cDup.pkRoot];
        for (uint16 s = 0; s < 3; s++) {
            shards[s] = s;
            es[s] = NiuMetaBatchAtm.Endpoint({
                epoch: 1,
                committeeRoot: roots[s],
                pkRoot: pkRoots[s],
                startHeight: 1000,
                startTime: uint64(vm.getBlockTimestamp())
            });
            ends[s] = es[s];
        }
        // atm first, against the predicted vault address; the vault installs it in its constructor
        address predicted = vm.computeCreateAddress(address(this), vm.getNonce(address(this)) + 1);
        atm = new NiuMetaBatchAtm(_params(predicted), shards, es);
        vault = new NiuMetaL1Vault(address(usdc), address(gov), address(auth), address(atm), NiuMetaL1Vault.BudgetParams(1e27, 0, 1e27), MIN_DEPOSIT_USDC6);
        assertEq(address(vault), predicted);
        assertEq(vault.atm(), address(atm));
        deployTime = vm.getBlockTimestamp();
        for (uint16 s = 0; s < 3; s++) {
            NiuMetaBatchAtm.AnchorView memory v;
            v.effCommit = lens.anchorCommitOf(atm, s, es[s]);
            v.effEpoch = 1;
            v.effTime = uint64(deployTime);
            sts[s] = codec.packAnchor(v);
            assertEq(keccak256(abi.encode(sts[s])), atm.anchorHash(s));
        }
    }


    function _params(address v) internal view returns (NiuMetaBatchAtm.Params memory p) {
        p.sp1Verifier = address(sp1);
        p.batchProgramVKey = keccak256("bv");
        p.keepAliveProgramVKey = keccak256("kv");
        p.riscZeroVerifier = address(r0);
        p.batchImageId = keccak256("bi");
        p.keepAliveImageId = keccak256("ki");
        p.chainId = 1;
        p.networkId = keccak256("net");
        p.vault = v;
        p.guardAuthority = address(auth);
        p.governance = address(gov);
        p.claimDelay = 1 hours;
        p.anchorDelay = 6 hours;
        p.largeClaimDelay = 1 days;
        p.largeThreshold = 1e30;
        p.d13SlopeBps = 10_000;
        p.unbondingSafetyMargin = 1 days;
        p.priorityWindow = 1 hours;
        p.dailyCapInitial = 1e12;
        p.dailyCapStep = 0;
        p.dailyCapFinal = 1e12;
        p.hourlyCapInitial = 1e11;
        p.hourlyCapStep = 0;
        p.hourlyCapFinal = 1e11;
        p.minWithdrawal = 1e6;
        p.tvlCapBps = 1250; // C-8 placeholder
    }

    // ── key material ─────────────────────────────────────────────────────────

    function _g1mul(uint256 sk) internal view returns (bytes memory pk) {
        (bool ok, bytes memory r) = address(0x0c).staticcall(abi.encodePacked(G1, sk));
        require(ok && r.length == 128, "g1msm");
        pk = r;
    }

    function _g2mul(bytes memory p, uint256 s) internal view returns (bytes memory q) {
        (bool ok, bytes memory r) = address(0x0e).staticcall(abi.encodePacked(p, s));
        require(ok && r.length == 256, "g2msm");
        q = r;
    }

    function _word(bytes memory b, uint256 off) internal pure returns (bytes32 w) {
        assembly {
            w := mload(add(add(b, 0x20), off))
        }
    }

    /// @dev Compressed (ZCash) encoding of an EIP-2537 G1 point: x with flags 0b100 / 0b101.
    function _compress(bytes memory pk) internal pure returns (bytes32 c0, bytes16 c1) {
        bytes32 x0 = _word(pk, 16);
        bytes16 x1 = bytes16(_word(pk, 48));
        bytes32 y0 = _word(pk, 80);
        bytes16 y1 = bytes16(_word(pk, 112));
        bool big = uint256(y0) > uint256(H0) || (y0 == H0 && uint128(y1) > uint128(H1));
        c0 = x0 | bytes32(uint256(big ? 0xa0 : 0x80) << 248);
        c1 = x1;
    }

    function _committee(Committee storage c, uint256 seed) internal {
        uint256 n = 129;
        bytes32[] memory k0 = new bytes32[](n);
        bytes16[] memory k1 = new bytes16[](n);
        bytes[] memory pks = new bytes[](n);
        uint256[] memory sks = new uint256[](n);
        for (uint256 i = 0; i < n; i++) {
            if (real) {
                sks[i] = (uint256(keccak256(abi.encode("sk", seed, i))) % (R - 1)) + 1;
                pks[i] = _g1mul(sks[i]);
            } else {
                bytes32 x0 = keccak256(abi.encode("x0", seed, i)) & ~bytes32(uint256(7) << 253);
                bytes32 x1 = keccak256(abi.encode("x1", seed, i)) & bytes32(type(uint256).max << 128);
                bytes32 y0 = keccak256(abi.encode("y0", seed, i)) >> 4;
                bytes32 y1 = keccak256(abi.encode("y1", seed, i)) & bytes32(type(uint256).max << 128);
                pks[i] = abi.encodePacked(bytes16(0), x0, bytes16(x1), bytes16(0), y0, bytes16(y1));
            }
            (k0[i], k1[i]) = _compress(pks[i]);
        }
        // insertion sort by compressed key (canonical committee order)
        for (uint256 i = 1; i < n; i++) {
            uint256 j = i;
            while (j > 0 && (uint256(k0[j - 1]) > uint256(k0[j]) || (k0[j - 1] == k0[j] && uint128(k1[j - 1]) > uint128(k1[j])))) {
                (k0[j - 1], k0[j]) = (k0[j], k0[j - 1]);
                (k1[j - 1], k1[j]) = (k1[j], k1[j - 1]);
                (pks[j - 1], pks[j]) = (pks[j], pks[j - 1]);
                (sks[j - 1], sks[j]) = (sks[j], sks[j - 1]);
                j--;
            }
        }
        bytes memory keys;
        for (uint256 i = 0; i < n; i++) {
            keys = abi.encodePacked(keys, k0[i], k1[i]);
            c.pks.push(pks[i]);
            c.sks.push(sks[i]);
        }
        c.keys = keys;
        c.root = keccak256(keys);
        bytes32[] memory lv = new bytes32[](n);
        for (uint256 i = 0; i < n; i++) {
            lv[i] = keccak256(c.pks[i]);
            c.leaves.push(lv[i]);
        }
        c.pkRoot = auth.pkRootOfLeaves(lv);
    }

    /// @dev Reference pkRoot: plain width-256 tree with zero leaves (independent of the contract's
    ///      zero-subtree shortcut).
    function _refRoot(bytes32[] memory leaves) internal pure returns (bytes32) {
        bytes32[] memory lv = new bytes32[](256);
        for (uint256 i = 0; i < leaves.length; i++) {
            lv[i] = leaves[i];
        }
        for (uint256 w = 256; w > 1; w /= 2) {
            for (uint256 j = 0; j < w / 2; j++) {
                lv[j] = keccak256(abi.encodePacked(lv[2 * j], lv[2 * j + 1]));
            }
        }
        return lv[0];
    }

    function _others(Committee storage c, uint256 mask) internal view returns (bytes32[] memory o) {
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

    // ── co-signatures ────────────────────────────────────────────────────────

    function _mask(uint256 n) internal pure returns (uint256 m) {
        // spread n signers over the committee: indices 0, 2, 4, … then fill odd ones
        for (uint256 i = 0; i < 129 && n > 0; i += 2) {
            m |= 1 << i;
            n--;
        }
        for (uint256 i = 1; i < 129 && n > 0; i += 2) {
            m |= 1 << i;
            n--;
        }
    }

    function _signerPks(Committee storage c, uint256 mask) internal view returns (bytes memory out) {
        for (uint256 i = 0; i < 129; i++) {
            if ((mask >> i) & 1 == 1) out = abi.encodePacked(out, c.pks[i]);
        }
    }

    function _sign(Committee storage c, uint256 mask, bytes32 body) internal view returns (bytes memory sig) {
        bytes memory h = auth.hashToG2(body);
        if (real) {
            uint256 s;
            for (uint256 i = 0; i < 129; i++) {
                if ((mask >> i) & 1 == 1) s = addmod(s, c.sks[i], R);
            }
            sig = _g2mul(h, s);
        } else {
            (bytes memory agg,) = harness.aggregateOnly(mask, _signerPks(c, mask), _others(c, mask));
            sig = MockExpand.expand(keccak256(abi.encodePacked(agg, h)), 8);
        }
    }

    function _cosign(uint16 shard, Committee storage c, uint256 mask, bytes32 body) internal view returns (bytes memory) {
        return _cosignWith(shard, _others(c, mask), mask, _signerPks(c, mask), _sign(c, mask, body));
    }

    function _cosignWith(uint16 shard, bytes32[] memory others, uint256 mask, bytes memory spks, bytes memory sig)
        internal
        view
        returns (bytes memory)
    {
        return abi.encode(
            NiuMetaPauseAuthority.CoSign({
                shard: shard,
                end: ends[shard],
                st: sts[shard],
                signers: mask,
                signerKeys: spks,
                otherLeaves: others,
                signature: sig
            })
        );
    }

    function _pi(bytes32 alertId) internal view returns (NiuMetaL1Vault.PauseIntent memory it) {
        it.alertId = alertId;
        it.validAfter = uint64(vm.getBlockTimestamp() - 10);
        it.validBefore = uint64(vm.getBlockTimestamp() + 600);
    }

    function _body(NiuMetaL1Vault.PauseIntent memory it) internal view returns (bytes32) {
        return vault.pauseIntentBodyHash(it);
    }

    // ── tests: vault pause through the real authority ────────────────────────

    function test_pause_44of129_ok() public {
        NiuMetaL1Vault.PauseIntent memory it = _pi("a-44");
        bytes memory cs = _cosign(0, cA, _mask(44), _body(it));
        vm.prank(address(0xA11CE)); // anyone submits
        vault.pauseWithThreshold(it, cs);
        assertTrue(vault.paused());
        assertEq(vault.pauseGeneration(), 1);
    }

    function test_pause_otherShardCommittee_ok() public {
        NiuMetaL1Vault.PauseIntent memory it = _pi("a-b");
        vault.pauseWithThreshold(it, _cosign(1, cB, _mask(60), _body(it)));
        assertTrue(vault.paused());
    }

    function test_pause_43_belowThreshold() public {
        NiuMetaL1Vault.PauseIntent memory it = _pi("a-43");
        bytes memory cs = _cosign(0, cA, _mask(43), _body(it));
        vm.expectRevert(NiuMetaL1Vault.L1V_ThresholdNotMet.selector);
        vault.pauseWithThreshold(it, cs);
    }

    function test_pause_nonMember_rejected() public {
        NiuMetaL1Vault.PauseIntent memory it = _pi("a-nm");
        uint256 mask = _mask(44);
        // signer key list of committee A but one entry replaced by a committee-B key
        bytes memory spks;
        uint256 k;
        for (uint256 i = 0; i < 129; i++) {
            if ((mask >> i) & 1 == 1) {
                spks = abi.encodePacked(spks, k == 5 ? cB.pks[i] : cA.pks[i]);
                k++;
            }
        }
        bytes memory cs = _cosignWith(0, _others(cA, mask), mask, spks, _sign(cA, mask, _body(it)));
        vm.expectRevert(NiuMetaPauseAuthority.PA_PkRootMismatch.selector);
        vault.pauseWithThreshold(it, cs);
        // B's committee opened against A's anchor ⇒ pkRoot mismatch
        cs = _cosignWith(0, _others(cB, mask), mask, _signerPks(cB, mask), _sign(cB, mask, _body(it)));
        vm.expectRevert(NiuMetaPauseAuthority.PA_PkRootMismatch.selector);
        vault.pauseWithThreshold(it, cs);
        // Merkle forgery: a forged non-signer leaf (e.g. to smuggle in an outsider) breaks the root
        bytes32[] memory o = _others(cA, mask);
        o[3] = keccak256(cB.pks[0]);
        cs = _cosignWith(0, o, mask, _signerPks(cA, mask), _sign(cA, mask, _body(it)));
        vm.expectRevert(NiuMetaPauseAuthority.PA_PkRootMismatch.selector);
        vault.pauseWithThreshold(it, cs);
        // swapping two signer keys (same set, wrong positions) breaks the root too
        bytes memory sw = _signerPks(cA, mask);
        bytes memory k0 = _sliceB(sw, 0, 128);
        bytes memory k1 = _sliceB(sw, 128, 128);
        sw = bytes.concat(k1, k0, _sliceB(sw, 256, sw.length - 256));
        cs = _cosignWith(0, _others(cA, mask), mask, sw, _sign(cA, mask, _body(it)));
        vm.expectRevert(NiuMetaPauseAuthority.PA_PkRootMismatch.selector);
        vault.pauseWithThreshold(it, cs);
        // malformed EIP-2537 padding of a signer key
        sw = _signerPks(cA, mask);
        sw[0] = 0x01;
        cs = _cosignWith(0, _others(cA, mask), mask, sw, _sign(cA, mask, _body(it)));
        vm.expectRevert(NiuMetaPauseAuthority.PA_BadSignerKeys.selector);
        vault.pauseWithThreshold(it, cs);
    }

    function test_pause_duplicateSigner_rejected() public {
        NiuMetaL1Vault.PauseIntent memory it = _pi("a-dup");
        uint256 mask = _mask(44);
        // the same member key presented for two set bits (one person counted twice)
        bytes memory spks;
        uint256 k;
        uint256 firstIx;
        for (uint256 i = 0; i < 129; i++) {
            if ((mask >> i) & 1 == 1) {
                if (k == 0) firstIx = i;
                spks = abi.encodePacked(spks, k == 1 ? cA.pks[firstIx] : cA.pks[i]);
                k++;
            }
        }
        bytes memory cs = _cosignWith(0, _others(cA, mask), mask, spks, _sign(cA, mask, _body(it)));
        vm.expectRevert(NiuMetaPauseAuthority.PA_PkRootMismatch.selector);
        vault.pauseWithThreshold(it, cs);
        // bits beyond the 129-member committee
        cs = _cosignWith(0, _others(cA, mask), mask | (uint256(1) << 129), spks, "");
        vm.expectRevert(NiuMetaPauseAuthority.PA_BadSignerBitmap.selector);
        vault.pauseWithThreshold(it, cs);
        // signer key count must equal popcount
        cs = _cosignWith(0, _others(cA, mask), mask, bytes.concat(spks, cA.pks[0]), _sign(cA, mask, _body(it)));
        vm.expectRevert(NiuMetaPauseAuthority.PA_BadSignerKeys.selector);
        vault.pauseWithThreshold(it, cs);
        // non-signer leaf count must equal 129 − popcount
        bytes32[] memory o = _others(cA, mask);
        bytes32[] memory o2 = new bytes32[](o.length - 1);
        for (uint256 i = 0; i < o2.length; i++) {
            o2[i] = o[i];
        }
        cs = _cosignWith(0, o2, mask, spks, _sign(cA, mask, _body(it)));
        vm.expectRevert(NiuMetaPauseAuthority.PA_BadSignerKeys.selector);
        vault.pauseWithThreshold(it, cs);
    }

    function test_pause_replay_rejected() public {
        NiuMetaL1Vault.PauseIntent memory it = _pi("a-replay");
        bytes memory cs = _cosign(0, cA, _mask(44), _body(it));
        vault.pauseWithThreshold(it, cs);
        vm.prank(address(gov));
        vault.unpause();
        vm.expectRevert(NiuMetaL1Vault.L1V_AlertAlreadyConsumed.selector);
        vault.pauseWithThreshold(it, cs);
        // the signature does not transfer to another alert id
        NiuMetaL1Vault.PauseIntent memory it2 = _pi("a-replay-2");
        vm.expectRevert(NiuMetaPauseAuthority.PA_BadSignature.selector);
        vault.pauseWithThreshold(it2, cs);
    }

    function test_pause_expired_rejected() public {
        NiuMetaL1Vault.PauseIntent memory it = _pi("a-exp");
        bytes memory cs = _cosign(0, cA, _mask(44), _body(it));
        vm.warp(it.validBefore + 1);
        vm.expectRevert(NiuMetaL1Vault.L1V_IntentOutsideWindow.selector);
        vault.pauseWithThreshold(it, cs);
        // stale committee: anchor older than maxAnchorAge ⇒ not acceptable
        vm.warp(deployTime + atm.maxAnchorAge() + atm.anchorDelay() + 1); // R-L3 stop-rights window
        it = _pi("a-stale");
        cs = _cosign(0, cA, _mask(44), _body(it));
        vm.expectRevert(NiuMetaL1Vault.L1V_CommitteeNotAcceptable.selector);
        vault.pauseWithThreshold(it, cs);
    }

    function test_pause_badSignature_rejected() public {
        NiuMetaL1Vault.PauseIntent memory it = _pi("a-bad");
        uint256 mask = _mask(44);
        bytes memory wrong = _sign(cA, mask, keccak256("other body"));
        bytes memory cs = _cosignWith(0, _others(cA, mask), mask, _signerPks(cA, mask), wrong);
        vm.expectRevert(NiuMetaPauseAuthority.PA_BadSignature.selector);
        vault.pauseWithThreshold(it, cs);
        // signature of a different signer set (one member dropped) does not verify either
        bytes memory fewer = _sign(cA, mask & ~uint256(1), _body(it));
        cs = _cosignWith(0, _others(cA, mask), mask, _signerPks(cA, mask), fewer);
        vm.expectRevert(NiuMetaPauseAuthority.PA_BadSignature.selector);
        vault.pauseWithThreshold(it, cs);
    }

    function test_pause_committeeOpening_mustBeEffectiveAnchor() public {
        NiuMetaL1Vault.PauseIntent memory it = _pi("a-open");
        bytes memory cs = _cosign(0, cA, _mask(44), _body(it));
        // wrong endpoint (claims another root) ⇒ not the anchored committee
        NiuMetaBatchAtm.Endpoint memory e = ends[0];
        ends[0].committeeRoot = cB.root;
        bytes memory cs2 = _cosign(0, cB, _mask(44), _body(it));
        ends[0] = e;
        vm.expectRevert(NiuMetaL1Vault.L1V_CommitteeNotAcceptable.selector);
        vault.pauseWithThreshold(it, cs2);
        // wrong anchor preimage
        NiuMetaBatchAtm.AnchorState memory s = sts[0];
        sts[0].meta ^= 1;
        cs2 = _cosign(0, cA, _mask(44), _body(it));
        sts[0] = s;
        vm.expectRevert(NiuMetaL1Vault.L1V_CommitteeNotAcceptable.selector);
        vault.pauseWithThreshold(it, cs2);
        // uninitialised shard
        cs2 = abi.encode(
            NiuMetaPauseAuthority.CoSign({
                shard: 9, end: ends[0], st: sts[0], signers: _mask(44),
                signerKeys: _signerPks(cA, _mask(44)), otherLeaves: _others(cA, _mask(44)),
                signature: _sign(cA, _mask(44), _body(it))
            })
        );
        vm.expectRevert(NiuMetaL1Vault.L1V_CommitteeNotAcceptable.selector);
        vault.pauseWithThreshold(it, cs2);
        vault.pauseWithThreshold(it, cs); // the genuine opening still works
    }

    /// @dev Keep-alive v3 (one shard) to endpoint `e2`, built on shard 0's effective endpoint; updates
    ///      `sts[0]` from the emitted event.
    function _ka0(NiuMetaBatchAtm.Endpoint memory e2) internal {
        NiuMetaBatchAtm.AnchorView memory v0 = codec.unpackAnchor(sts[0]);
        bytes32 effNow = v0.pendCommit != bytes32(0) && vm.getBlockTimestamp() >= v0.pendReadyAt ? v0.pendCommit : v0.effCommit;
        uint64 prevH = v0.pendCommit != bytes32(0) && vm.getBlockTimestamp() >= v0.pendReadyAt ? pendH : ends[0].startHeight;
        bytes memory pv = abi.encodePacked(
            keccak256("NiuMeta_EthAnchorKeepAlive_v3"), bytes32(uint256(0x0302)), bytes32(uint256(1)), keccak256("net"),
            bytes32(uint256(uint160(address(atm)))), bytes32(uint256(1))
        );
        pv = abi.encodePacked(
            pv, bytes32(0), effNow, bytes32(uint256(prevH)), bytes32(uint256(e2.epoch)), e2.committeeRoot, e2.pkRoot,
            bytes32(uint256(e2.startHeight)), bytes32(uint256(e2.startTime)), bytes32(0), bytes32(0),
            bytes32(vm.getBlockTimestamp()), bytes32(0)
        );
        sp1.approve(keccak256("kv"), pv);
        r0.approve(keccak256("ki"), pv);
        NiuMetaBatchAtm.AnchorState[] memory a = new NiuMetaBatchAtm.AnchorState[](1);
        a[0] = sts[0];
        vm.recordLogs();
        atm.keepAlive("ok", "r0ok", pv, a);
        Vm.Log[] memory logs = vm.getRecordedLogs();
        for (uint256 i = 0; i < logs.length; i++) {
            if (logs[i].topics[0] == NiuMetaBatchAtm.AnchorUpdated.selector) {
                sts[0] = abi.decode(logs[i].data, (NiuMetaBatchAtm.AnchorState));
            }
        }
        assertEq(keccak256(abi.encode(sts[0])), atm.anchorHash(0));
        pendH = e2.startHeight;
    }

    uint64 internal pendH;

    function _epB(uint64 epoch, Committee storage c, uint64 h) internal view returns (NiuMetaBatchAtm.Endpoint memory) {
        return NiuMetaBatchAtm.Endpoint({
            epoch: epoch, committeeRoot: c.root, pkRoot: c.pkRoot, startHeight: h, startTime: uint64(vm.getBlockTimestamp())
        });
    }

    /// @dev After a keep-alive creates a pending anchor for committee B on shard 0, B cannot sign for
    ///      shard 0 (pending is never accepted) while A (still effective) can.
    function test_pause_pendingCommittee_notAccepted() public {
        NiuMetaBatchAtm.Endpoint memory e2 = _epB(2, cB, 2000);
        _ka0(e2);
        NiuMetaL1Vault.PauseIntent memory it = _pi("a-pend");
        NiuMetaBatchAtm.Endpoint memory e = ends[0];
        ends[0] = e2;
        bytes memory cs = _cosign(0, cB, _mask(44), _body(it));
        ends[0] = e;
        vm.expectRevert(NiuMetaL1Vault.L1V_CommitteeNotAcceptable.selector);
        vault.pauseWithThreshold(it, cs);
        vault.pauseWithThreshold(it, _cosign(0, cA, _mask(44), _body(it)));
    }

    /// @dev G-4 (real authority): after B is promoted on shard 0, A is the PREVIOUS committee: it may
    ///      still pause the vault, freeze, and ROLLBACK shard 0; B (effective) may not roll back; once A
    ///      is older than the anchor-age fence it loses every right.
    function test_g4_previousCommittee_rights_realAuthority() public {
        NiuMetaBatchAtm.Endpoint memory eA = ends[0];
        NiuMetaBatchAtm.Endpoint memory e2 = _epB(2, cB, 2000);
        _ka0(e2);
        vm.warp(vm.getBlockTimestamp() + 6 hours);
        // promote B by a keep-alive to epoch 3 (committee C = cDup keys)
        NiuMetaBatchAtm.Endpoint memory e3 = _epB(3, cDup, 3000);
        _ka0(e3);
        NiuMetaBatchAtm.AnchorView memory v = codec.unpackAnchor(sts[0]);
        assertEq(v.effCommit, lens.anchorCommitOf(atm, 0, e2), "B effective");
        assertEq(v.prevCommit, lens.anchorCommitOf(atm, 0, eA), "A previous");
        assertEq(atm.committeeRole(0, sts[0], eA), 2);
        assertEq(atm.committeeRole(0, sts[0], e2), 1);
        // A (previous) can pause the vault
        NiuMetaL1Vault.PauseIntent memory pi = _pi("g4-pause");
        vault.pauseWithThreshold(pi, _cosign(0, cA, _mask(44), _body(pi)));
        assertTrue(vault.paused());
        // B (effective) cannot ROLLBACK
        NiuMetaBatchAtm.GuardIntent memory it = NiuMetaBatchAtm.GuardIntent({
            alertId: "g4-rb",
            validAfter: uint64(vm.getBlockTimestamp() - 1),
            validBefore: uint64(vm.getBlockTimestamp() + 600),
            action: 4,
            shard: 0,
            target: v.effCommit,
            targetSeq: v.effSeq
        });
        NiuMetaBatchAtm.BatchMeta memory m;
        ends[0] = e2;
        bytes memory csB = _cosign(0, cB, _mask(44), this.guardBody(it));
        vm.expectRevert(NiuMetaBatchAtm.BA_GuardRoleNotAllowed.selector);
        atm.guardWithThreshold(it, csB, sts[0], m);
        // A (previous) can
        ends[0] = eA;
        bytes memory csA = _cosign(0, cA, _mask(44), this.guardBody(it));
        vm.recordLogs();
        atm.guardWithThreshold(it, csA, sts[0], m);
        Vm.Log[] memory logs = vm.getRecordedLogs();
        for (uint256 i = 0; i < logs.length; i++) {
            if (logs[i].topics[0] == NiuMetaBatchAtm.AnchorUpdated.selector) {
                sts[0] = abi.decode(logs[i].data, (NiuMetaBatchAtm.AnchorState));
            }
        }
        v = codec.unpackAnchor(sts[0]);
        assertEq(v.effCommit, lens.anchorCommitOf(atm, 0, eA), "rolled back to A");
        assertEq(v.prevCommit, bytes32(0));
        assertEq(v.pendCommit, bytes32(0), "C pending voided too");
        assertTrue(atm.isFrozen(0));
        assertTrue(atm.voidedTransition(lens.batchKey(atm, 0, 1)), "B transition voided");
        assertTrue(atm.voidedTransition(lens.batchKey(atm, 0, 2)), "C transition voided");
    }

    function test_g4_stalePrevious_afterFence_rejected() public {
        NiuMetaBatchAtm.Endpoint memory eA = ends[0];
        _ka0(_epB(2, cB, 2000));
        vm.warp(vm.getBlockTimestamp() + 6 hours);
        _ka0(_epB(3, cDup, 3000));
        // A's own age (from its epoch start = deploy time) beyond maxAnchorAge ⇒ no rights at all
        vm.warp(deployTime + atm.maxAnchorAge() + atm.anchorDelay() + 1 hours + 1); // R-L3 window + PREV_GRACE
        assertEq(atm.committeeRole(0, sts[0], eA), 0);
        NiuMetaL1Vault.PauseIntent memory pi = _pi("g4-stale");
        bytes memory cs = _cosign(0, cA, _mask(44), _body(pi));
        vm.expectRevert(NiuMetaL1Vault.L1V_CommitteeNotAcceptable.selector);
        vault.pauseWithThreshold(pi, cs);
    }

    // ── atm guard through the same authority ─────────────────────────────────

    function test_atmGuard_freeze_44_ok_and_replay() public {
        NiuMetaBatchAtm.GuardIntent memory it = NiuMetaBatchAtm.GuardIntent({
            alertId: "g-1",
            validAfter: uint64(vm.getBlockTimestamp() - 1),
            validBefore: uint64(vm.getBlockTimestamp() + 600),
            action: 1,
            shard: 1,
            target: bytes32(0),
            targetSeq: 0
        });
        NiuMetaBatchAtm.BatchMeta memory m;
        bytes memory cs = _cosign(0, cA, _mask(44), this.guardBody(it));
        // 43 signers fail
        bytes memory weak = _cosign(0, cA, _mask(43), this.guardBody(it));
        vm.expectRevert(NiuMetaBatchAtm.BA_ThresholdNotMet.selector);
        atm.guardWithThreshold(it, weak, sts[1], m);
        atm.guardWithThreshold(it, cs, sts[1], m);
        assertTrue(atm.isFrozen(1));
        vm.prank(address(gov));
        atm.unfreeze(1);
        vm.expectRevert(NiuMetaBatchAtm.BA_AlertConsumed.selector);
        atm.guardWithThreshold(it, cs, sts[1], m);
        // a vault-pause co-signature cannot be replayed as an atm guard (different body)
        NiuMetaL1Vault.PauseIntent memory pi = _pi("g-2");
        it.alertId = "g-2";
        bytes memory pauseCs = _cosign(0, cA, _mask(44), _body(pi));
        vm.expectRevert(NiuMetaPauseAuthority.PA_BadSignature.selector);
        atm.guardWithThreshold(it, pauseCs, sts[1], m);
        // expired guard intent
        vm.warp(it.validBefore + 1);
        vm.expectRevert(NiuMetaBatchAtm.BA_IntentOutsideWindow.selector);
        atm.guardWithThreshold(it, cs, sts[1], m);
    }

    function guardBody(NiuMetaBatchAtm.GuardIntent calldata it) external view returns (bytes32) {
        return lens.guardIntentBodyHash(atm, it);
    }

    // ── gas ──────────────────────────────────────────────────────────────────

    function test_gas_pause_44_and_129() public {
        uint256[2] memory ns = [uint256(44), 129];
        for (uint256 k = 0; k < 2; k++) {
            NiuMetaL1Vault.PauseIntent memory it = _pi(bytes32(ns[k]));
            bytes memory cs = _cosign(0, cA, _mask(ns[k]), _body(it));
            uint256 g = gasleft();
            vault.pauseWithThreshold(it, cs);
            g -= gasleft();
            emit log_named_uint(real ? "pauseWithThreshold exec gas (real EIP-2537), signers" : "pauseWithThreshold exec gas (MOCK precompiles), signers", ns[k]);
            emit log_named_uint("  gas", g);
            emit log_named_uint("  cosign calldata bytes", cs.length);
            vm.prank(address(gov));
            vault.unpause();
        }
    }

    // ── known-answer test against blst (real precompiles only) ───────────────

    /// @dev Vectors produced by `blst 0.3.16` (min_pk): `SecretKey::key_gen([i+1; 32])`, i = 0..2,
    ///      `sign(0x5a × 32, DST)`, aggregated. Proves RFC 9380 hash_to_curve + sign-bit decoding
    ///      interoperate with a standard signer (NiuMeta nodes sign with blst / bls12_381).
    function test_blst_knownAnswer() public {
        if (!_needReal()) return;
        bytes memory pks = bytes.concat(
            hex"0000000000000000000000000000000015a254501b7733239ed3cec4d56737977bd09ede881d8a234560e83e5525017add3b1dcc3eabfb85e12a4131b19c253b0000000000000000000000000000000009d4984959de1b75ed9379860a2c07d1576916055ddc967e28765e043968c02328b6b78f23414ad5e179c3cc7bbed432",
            hex"000000000000000000000000000000000c80a5e08c712d5f08f0306ad743f7d8c215d982489b84a1d6ba805733d94c006e8938f9089a75db3ffa135af33bc69a000000000000000000000000000000000e11d357778f22dfcfd979b83b62241af34ae4b5bd205750382b3ffd293d4cb5063e3aa3a870884ed6e9f3acfde1a4c3",
            hex"0000000000000000000000000000000016df714a5cc9ddd2298546dce3d6d3827762a6d5b1c2a91e5ca93c9c898b1b4319cc105c493212a55b63080732ec22490000000000000000000000000000000007af606f64049d6ab7b57c1be4114edb965ab2cef5592869ccb248b3ea6170fbf071f34e82f1635bfb371a67711e61ca"
        );
        bytes memory sig =
            hex"0000000000000000000000000000000005ca786e940523c7d7095277e545aeba742e8b569950019c4ea7735827e7919c3e8dd60d9038718c50c1bb5e02e5ea6e0000000000000000000000000000000004bee47f98cff615d09ca72c5687e235b9dd5261afa6739119998e46f5b07bb8312b84367b76acc85a670e8d1da9391200000000000000000000000000000000149e716c087b63c533d8596f31484e6086b7e1139c45128017a28902f294ebcdc24389c019449ffac4ba2ad4dd7c4e600000000000000000000000000000000019c4d9c4ef647e3b1117798aa07e8124b2c6aa12ca3e4692b6dc9a03bac5d84908adbf0773e769435d0fc8317c21cc12";
        bytes32 m = bytes32(0x5a5a5a5a5a5a5a5a5a5a5a5a5a5a5a5a5a5a5a5a5a5a5a5a5a5a5a5a5a5a5a5a);
        bytes32[] memory others = new bytes32[](126); // members 3..128 absent (zero leaves; root unused here)
        assertTrue(harness.aggregateAndVerify(7, pks, others, m, sig), "blst aggregate verifies");
        assertFalse(harness.aggregateAndVerify(7, pks, others, keccak256("x"), sig), "other message");
        // negate key 0 (y := p − y): still on the curve, different aggregate ⇒ pairing fails
        bytes memory neg = bytes.concat(_sliceB(pks, 0, 64), _negY(_sliceB(pks, 64, 64)), _sliceB(pks, 128, 256));
        assertFalse(harness.aggregateAndVerify(7, neg, others, m, sig), "negated key");
    }

    /// @dev L-3: without EIP-2537 a real-curve test is reported as skipped (`vm.skip`), never silently passed;
    ///      with `NIUMETA_REQUIRE_EIP2537=1` (Prague run / release gate) setUp already failed.
    function _needReal() internal returns (bool) {
        if (real) return true;
        vm.skip(true);
        return false;
    }

    /// @notice Info-1 (audit 2026-11-11): identity points are refused. Keys P and −P aggregate to the identity;
    ///         with the identity signature the bare pairing equation e(O, H(m)) · e(−G1, O) == 1 holds for ANY
    ///         message (shown on the raw precompile), so the authority must reject both before pairing.
    function test_info1_identityAggregateAndSignature_rejected() public {
        if (!_needReal()) return;
        bytes memory p = cA.pks[0];
        bytes memory negP = bytes.concat(_sliceB(p, 0, 64), _negY(_sliceB(p, 64, 64)));
        bytes32[] memory others = new bytes32[](127);
        bytes memory zeroSig = new bytes(256);
        (bytes memory agg,) = harness.aggregateOnly(3, bytes.concat(p, negP), others);
        assertEq(agg, new bytes(128), "P + (-P) = identity");
        bytes memory raw = bytes.concat(
            agg,
            auth.hashToG2(keccak256("any message")),
            hex"0000000000000000000000000000000017f1d3a73197d7942695638c4fa9ac0fc3688c4f9774b905a14e3a3f171bac586c55e83ff97a1aeffb3af00adb22c6bb00000000000000000000000000000000114d1d6855d545a8aa7d76c8cf2e21f267816aef1db507c96655b9d5caac42364e6f38ba0ecb751bad54dcd6b939c2ca",
            zeroSig
        );
        (bool ok, bytes memory r) = address(0x0f).staticcall(raw);
        assertTrue(ok && abi.decode(r, (uint256)) == 1, "precondition: raw pairing accepts the identity pair");
        assertFalse(harness.aggregateAndVerify(3, bytes.concat(p, negP), others, keccak256("any message"), zeroSig));
        // identity signature with a genuine aggregate
        assertFalse(harness.aggregateAndVerify(1, p, new bytes32[](128), keccak256("any message"), zeroSig));
    }

    /// @notice Info-1: an identity (all-zero) signer key is refused (also under the cancun stand-ins).
    function test_info1_identitySignerKey_rejected() public {
        vm.expectRevert(NiuMetaPauseAuthority.PA_BadSignerKeys.selector);
        harness.aggregateOnly(1, new bytes(128), new bytes32[](128));
        bytes memory keys = bytes.concat(cA.pks[0], new bytes(128));
        vm.expectRevert(NiuMetaPauseAuthority.PA_BadSignerKeys.selector);
        harness.aggregateOnly(3, keys, new bytes32[](127));
    }

    function _sliceB(bytes memory b, uint256 from, uint256 len) internal pure returns (bytes memory r) {
        r = new bytes(len);
        for (uint256 i = 0; i < len; i++) {
            r[i] = b[from + i];
        }
    }

    /// @dev p − y for a 64-byte EIP-2537 field element (y < p).
    function _negY(bytes memory y) internal pure returns (bytes memory) {
        uint256 hi;
        uint256 lo;
        assembly {
            hi := mload(add(y, 0x20)) // 16 zero ‖ top 16 bytes
            lo := mload(add(y, 0x40))
        }
        uint256 pHi = 0x000000000000000000000000000000001a0111ea397fe69a4b1ba7b6434bacd7;
        uint256 pLo = 0x64774b84f38512bf6730d2a0f6b0f6241eabfffeb153ffffb9feffffffffaaab;
        uint256 rLo;
        uint256 borrow;
        unchecked {
            rLo = pLo - lo;
            borrow = lo > pLo ? 1 : 0;
        }
        return abi.encodePacked(pHi - hi - borrow, rLo);
    }

    /// @dev pkRoot: the contract's zero-subtree shortcut equals the plain width-256 zero-padded tree.
    function test_pkRoot_matchesReferenceTree() public view {
        assertEq(cA.pkRoot, _refRoot(cA.leaves));
        assertEq(cB.pkRoot, _refRoot(cB.leaves));
        assertEq(auth.pkLeaf(cA.pks[7]), cA.leaves[7]);
    }

    /// @dev The authority holds no state and exposes no write entry point.
    function test_authority_isStatelessAndOwnerless() public view {
        assertEq(auth.THRESHOLD(), 44);
        assertEq(auth.COMMITTEE_SIZE(), 129);
        for (uint256 i = 0; i < 16; i++) {
            assertEq(vm.load(address(auth), bytes32(i)), bytes32(0));
        }
    }
}

