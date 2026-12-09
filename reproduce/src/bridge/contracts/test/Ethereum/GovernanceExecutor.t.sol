// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;
import {MIN_DEPOSIT_USDC6} from "./L1VaultMocks.sol";

import {Test, Vm} from "forge-std/Test.sol";
import {AnchorCodecHarness} from "./mocks/AnchorCodecHarness.sol";
import {NiuMetaBatchAtmLens} from "../../src/Ethereum/NiuMetaBatchAtmLens.sol";
import {NiuMetaPauseAuthority} from "../../src/Ethereum/NiuMetaPauseAuthority.sol";
import {NiuMetaBatchAtm} from "../../src/Ethereum/NiuMetaBatchAtm.sol";
import {NiuMetaL1Vault} from "../../src/Ethereum/NiuMetaL1Vault.sol";
import {NiuMetaGovernanceExecutor} from "../../src/Ethereum/NiuMetaGovernanceExecutor.sol";
import {NiuMetaGovernanceAuthority} from "../../src/Ethereum/NiuMetaGovernanceAuthority.sol";
import {BatchAtmMockSP1, BatchAtmMockRiscZero} from "./mocks/BatchAtmMocks.sol";
import {L1VaultMockFiatToken} from "./L1VaultMocks.sol";
import {MockG1Add, MockG2Add, MockMapFp2, MockPairing, MockExpand, PauseAuthorityHarness} from "./PauseAuthority.t.sol";

/// @notice G-10 executor against the REAL vault, atm and pause authority. Under `--evm-version prague`
///         the BLS path is real EIP-2537 (keys / signatures from G1MSM / G2MSM); under cancun the same
///         control flow runs on the authority test's precompile stand-ins.
contract GovernanceExecutorTest is Test {
    AnchorCodecHarness internal codec = new AnchorCodecHarness();
    NiuMetaBatchAtmLens internal lens = new NiuMetaBatchAtmLens();
    NiuMetaPauseAuthority internal auth;
    NiuMetaGovernanceAuthority internal gauth;
    PauseAuthorityHarness internal harness;
    NiuMetaGovernanceExecutor internal ge;
    NiuMetaBatchAtm internal atm;
    NiuMetaL1Vault internal vault;
    BatchAtmMockSP1 internal sp1;
    BatchAtmMockRiscZero internal r0;
    L1VaultMockFiatToken internal usdc;
    bool internal real;
    uint256 internal deployTime;

    uint256 internal constant R = 0x73eda753299d7d483339d80809a1d80553bda402fffe5bfeffffffff00000001;
    bytes32 internal constant H0 = 0x0d0088f51cbff34d258dd3db21a5d66bb23ba5c279c2895fb39869507b587b12;
    bytes16 internal constant H1 = 0x0f55ffff58a9ffffdcff7fffffffd555;
    bytes internal constant G1 =
        hex"0000000000000000000000000000000017f1d3a73197d7942695638c4fa9ac0fc3688c4f9774b905a14e3a3f171bac586c55e83ff97a1aeffb3af00adb22c6bb0000000000000000000000000000000008b3f481e3aaa0f1a09e30ed741d8ae4fcf5e095d5d00af600db18cb2c04b3edd03cc744a2888ae40caa232946c5e7e1";

    struct Committee {
        bytes[] pks;
        uint256[] sks;
        bytes32 root;
        bytes32 pkRoot;
        bytes32[] leaves;
    }

    Committee internal cA; // shard 0
    Committee internal cB; // shard 1
    Committee internal cC; // hand-off target on shard 0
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
        gauth = new NiuMetaGovernanceAuthority();
        harness = new PauseAuthorityHarness();
        _committee(cA, 1);
        _committee(cB, 2);
        _committee(cC, 3);
        sp1 = new BatchAtmMockSP1();
        r0 = new BatchAtmMockRiscZero();
        usdc = new L1VaultMockFiatToken();
        uint16[] memory shards = new uint16[](2);
        NiuMetaBatchAtm.Endpoint[] memory es = new NiuMetaBatchAtm.Endpoint[](2);
        bytes32[2] memory roots = [cA.root, cB.root];
        bytes32[2] memory pkRoots = [cA.pkRoot, cB.pkRoot];
        for (uint16 s = 0; s < 2; s++) {
            shards[s] = s;
            es[s] = NiuMetaBatchAtm.Endpoint({
                epoch: 1, committeeRoot: roots[s], pkRoot: pkRoots[s], startHeight: 1000, startTime: uint64(vm.getBlockTimestamp())
            });
            ends[s] = es[s];
        }
        // deployment order: executor (predicted vault) → atm (predicted vault, governance = executor) → vault
        uint64 n = vm.getNonce(address(this));
        address predictedVault = vm.computeCreateAddress(address(this), n + 2);
        ge = new NiuMetaGovernanceExecutor(predictedVault, address(gauth));
        atm = new NiuMetaBatchAtm(_params(predictedVault), shards, es);
        vault = new NiuMetaL1Vault(address(usdc), address(ge), address(auth), address(atm), NiuMetaL1Vault.BudgetParams(1e27, 0, 1e27), MIN_DEPOSIT_USDC6);
        assertEq(address(vault), predictedVault);
        assertEq(vault.governance(), address(ge));
        assertEq(atm.governance(), address(ge));
        deployTime = vm.getBlockTimestamp();
        for (uint16 s = 0; s < 2; s++) {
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
        p.governance = address(ge);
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
        p.tvlCapBps = 1250;
    }

    // ── key material / co-signatures (same construction as PauseAuthority.t.sol) ──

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
                sks[i] = (uint256(keccak256(abi.encode("gsk", seed, i))) % (R - 1)) + 1;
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
        bytes32[] memory lv = new bytes32[](n);
        for (uint256 i = 0; i < n; i++) {
            keys = abi.encodePacked(keys, k0[i], k1[i]);
            c.pks.push(pks[i]);
            c.sks.push(sks[i]);
            lv[i] = keccak256(pks[i]);
            c.leaves.push(lv[i]);
        }
        c.root = keccak256(keys);
        c.pkRoot = auth.pkRootOfLeaves(lv);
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

    function _mask(uint256 n) internal pure returns (uint256 m) {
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
        return _signWith(auth, c, mask, body);
    }

    function _signWith(NiuMetaPauseAuthority au, Committee storage c, uint256 mask, bytes32 body)
        internal
        view
        returns (bytes memory sig)
    {
        bytes memory h = au.hashToG2(body);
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

    /// @dev Stop co-signature (pause DST).
    function _cosign(uint16 shard, Committee storage c, uint256 n, bytes32 body) internal view returns (bytes memory) {
        return _cosignWith(auth, shard, c, n, body);
    }

    /// @dev Governance co-signature (G10-L3: governance DST).
    function _cosignG(uint16 shard, Committee storage c, uint256 n, bytes32 body) internal view returns (bytes memory) {
        return _cosignWith(gauth, shard, c, n, body);
    }

    function _cosignWith(NiuMetaPauseAuthority au, uint16 shard, Committee storage c, uint256 n, bytes32 body)
        internal
        view
        returns (bytes memory)
    {
        uint256 mask = _mask(n);
        return abi.encode(
            NiuMetaPauseAuthority.CoSign({
                shard: shard,
                end: ends[shard],
                st: sts[shard],
                signers: mask,
                signerKeys: _signerPks(c, mask),
                otherLeaves: _others(c, mask),
                signature: _signWith(au, c, mask, body)
            })
        );
    }

    // ── actions ──────────────────────────────────────────────────────────────

    function _act(uint16 shard, uint64 seq, uint8 kind, address target, bytes32 arg)
        internal
        view
        returns (NiuMetaGovernanceExecutor.Action memory a)
    {
        a.shard = shard;
        a.seq = seq;
        a.kind = kind;
        a.target = target;
        a.arg = arg;
        a.validUntil = uint64(vm.getBlockTimestamp() + 7 days);
        // G10-M1: lifts name the CURRENT stop nonce; G10-L2: proposals bind the candidate's code
        if (kind == 2) a.nonce = uint64(vault.stopNonce());
        if (kind == 4 && uint256(arg) <= type(uint16).max) a.nonce = uint64(atm.freezeNonce(uint16(uint256(arg))));
        if (kind == 5) a.nonce = uint64(atm.haltNonce());
        if (kind == 3) {
            address na = address(uint160(uint256(arg)));
            if (na.code.length != 0) {
                a.codeHash = na.codehash;
                a.configHash = vault.atmConfigHash(na);
            } else {
                a.codeHash = keccak256("undeployed");
                a.configHash = keccak256("undeployed");
            }
        }
    }

    function hashOf(NiuMetaGovernanceExecutor.Action calldata a) external view returns (bytes32) {
        return ge.actionHash(a);
    }

    function _queueBy(NiuMetaGovernanceExecutor.Action memory a, Committee storage c, uint256 n) internal returns (bytes32) {
        return ge.queue(a, _cosignG(a.shard, c, n, this.hashOf(a)));
    }

    function _thresholdPause(bytes32 alertId, uint256 n) internal {
        NiuMetaL1Vault.PauseIntent memory it = NiuMetaL1Vault.PauseIntent({
            alertId: alertId, validAfter: uint64(vm.getBlockTimestamp() - 10), validBefore: uint64(vm.getBlockTimestamp() + 600)
        });
        vault.pauseWithThreshold(it, _cosign(0, cA, n, vault.pauseIntentBodyHash(it)));
    }

    function _freeze(uint16 shard) internal {
        NiuMetaBatchAtm.GuardIntent memory it = NiuMetaBatchAtm.GuardIntent({
            alertId: keccak256(abi.encode("frz", shard, vm.getBlockTimestamp())),
            validAfter: uint64(vm.getBlockTimestamp() - 1),
            validBefore: uint64(vm.getBlockTimestamp() + 600),
            action: 1,
            shard: shard,
            target: bytes32(0),
            targetSeq: 0
        });
        NiuMetaBatchAtm.BatchMeta memory m;
        atm.guardWithThreshold(it, _cosign(0, cA, 44, lens.guardIntentBodyHash(atm, it)), sts[shard], m);
    }

    bytes32 internal constant NOARG = bytes32(0);

    // ── PAUSE: immediate ─────────────────────────────────────────────────────

    function test_pause_99_executesAtQueue() public {
        NiuMetaGovernanceExecutor.Action memory a = _act(0, 1, 1, address(vault), NOARG);
        bytes32 h = _queueBy(a, cA, 99);
        assertTrue(vault.paused());
        assertTrue(ge.executed(h));
        assertEq(ge.lastSeq(0), 1);
        vm.expectRevert(NiuMetaGovernanceExecutor.GE_AlreadyExecuted.selector);
        ge.execute(a);
    }

    function test_threshold_98_and_43_rejected() public {
        NiuMetaGovernanceExecutor.Action memory a = _act(0, 1, 1, address(vault), NOARG);
        bytes32 h = this.hashOf(a);
        bytes memory c98 = _cosignG(0, cA, 98, h);
        bytes memory c43 = _cosignG(0, cA, 43, h);
        vm.expectRevert(NiuMetaGovernanceExecutor.GE_ThresholdNotMet.selector);
        ge.queue(a, c98);
        vm.expectRevert(NiuMetaGovernanceExecutor.GE_ThresholdNotMet.selector);
        ge.queue(a, c43); // authority status 2
        assertFalse(vault.paused());
        _queueBy(a, cA, 129);
        assertTrue(vault.paused());
    }

    // ── timelock / replay / expiry ───────────────────────────────────────────

    function test_unpause_timelock_doubleExecute_window() public {
        _thresholdPause("p1", 44);
        NiuMetaGovernanceExecutor.Action memory a = _act(0, 1, 2, address(vault), NOARG);
        bytes32 h = _queueBy(a, cA, 99);
        assertEq(ge.eta(h), vm.getBlockTimestamp() + 3 days);
        vm.expectRevert(NiuMetaGovernanceExecutor.GE_TimelockNotExpired.selector);
        ge.execute(a);
        vm.warp(vm.getBlockTimestamp() + 3 days - 1);
        vm.expectRevert(NiuMetaGovernanceExecutor.GE_TimelockNotExpired.selector);
        ge.execute(a);
        vm.warp(vm.getBlockTimestamp() + 1);
        ge.execute(a);
        assertFalse(vault.paused());
        vm.expectRevert(NiuMetaGovernanceExecutor.GE_AlreadyExecuted.selector);
        ge.execute(a);
        // a second queued action not executed within EXPIRY is dead
        _thresholdPause("p2", 44);
        NiuMetaGovernanceExecutor.Action memory b = _act(0, 2, 2, address(vault), NOARG);
        bytes32 hb = _queueBy(b, cA, 99);
        vm.warp(ge.eta(hb) + 7 days + 1);
        vm.expectRevert(NiuMetaGovernanceExecutor.GE_ExecutionWindowPassed.selector);
        ge.execute(b);
    }

    function test_replay_sameOrLowerSeq_rejected() public {
        NiuMetaGovernanceExecutor.Action memory a = _act(0, 5, 1, address(vault), NOARG);
        bytes memory cs = _cosignG(0, cA, 99, this.hashOf(a));
        ge.queue(a, cs);
        vm.expectRevert(NiuMetaGovernanceExecutor.GE_SeqNotIncreasing.selector);
        ge.queue(a, cs);
        NiuMetaGovernanceExecutor.Action memory lower = _act(0, 4, 1, address(vault), NOARG);
        bytes memory csl = _cosignG(0, cA, 99, this.hashOf(lower));
        vm.expectRevert(NiuMetaGovernanceExecutor.GE_SeqNotIncreasing.selector);
        ge.queue(lower, csl);
        // sequence numbers are per signing shard
        NiuMetaGovernanceExecutor.Action memory s1 = _act(1, 1, 1, address(vault), NOARG);
        _queueBy(s1, cB, 99);
        assertEq(ge.lastSeq(1), 1);
    }

    function test_validUntil_expired_rejected() public {
        NiuMetaGovernanceExecutor.Action memory a = _act(0, 1, 1, address(vault), NOARG);
        bytes memory cs = _cosignG(0, cA, 99, this.hashOf(a));
        vm.warp(uint256(a.validUntil) + 1);
        vm.expectRevert(NiuMetaGovernanceExecutor.GE_Expired.selector);
        ge.queue(a, cs);
    }

    function test_wrongChain_rejected() public {
        NiuMetaGovernanceExecutor.Action memory a = _act(0, 1, 1, address(vault), NOARG);
        bytes memory cs = _cosignG(0, cA, 99, this.hashOf(a)); // signed for chain 1
        vm.chainId(11155111);
        vm.expectRevert(NiuMetaPauseAuthority.PA_BadSignature.selector);
        ge.queue(a, cs);
    }

    function test_otherExecutor_rejected() public {
        // a body signed for another executor (other deployment) does not verify here
        NiuMetaGovernanceExecutor other = new NiuMetaGovernanceExecutor(address(vault), address(gauth));
        NiuMetaGovernanceExecutor.Action memory a = _act(0, 1, 1, address(vault), NOARG);
        bytes memory cs = _cosignG(0, cA, 99, other.actionHash(a));
        vm.expectRevert(NiuMetaPauseAuthority.PA_BadSignature.selector);
        ge.queue(a, cs);
    }

    // ── forged authentication ────────────────────────────────────────────────

    function test_forged_tamperedField_otherShard_otherCommittee() public {
        NiuMetaGovernanceExecutor.Action memory a = _act(0, 1, 3, address(vault), bytes32(uint256(uint160(address(0xbeef)))));
        bytes memory cs = _cosignG(0, cA, 99, this.hashOf(a));
        NiuMetaGovernanceExecutor.Action memory t = a;
        t.arg = bytes32(uint256(uint160(address(0xdead))));
        vm.expectRevert(NiuMetaPauseAuthority.PA_BadSignature.selector);
        ge.queue(t, cs);
        // shard 1's committee signs a shard-0 action ⇒ shard mismatch
        NiuMetaGovernanceExecutor.Action memory p = _act(0, 1, 1, address(vault), NOARG);
        bytes memory csB = _cosignG(1, cB, 99, this.hashOf(p));
        vm.expectRevert(NiuMetaGovernanceExecutor.GE_ShardMismatch.selector);
        ge.queue(p, csB);
        // committee B's keys presented as shard 0's opening ⇒ pkRoot mismatch
        bytes32 h = this.hashOf(p);
        uint256 mask = _mask(99);
        bytes memory forged = abi.encode(
            NiuMetaPauseAuthority.CoSign({
                shard: 0,
                end: ends[0],
                st: sts[0],
                signers: mask,
                signerKeys: _signerPks(cB, mask),
                otherLeaves: _others(cB, mask),
                signature: _signWith(gauth, cB, mask, h)
            })
        );
        vm.expectRevert(NiuMetaPauseAuthority.PA_PkRootMismatch.selector);
        ge.queue(p, forged);
        // a vault pause-intent co-signature is not a governance co-signature
        NiuMetaL1Vault.PauseIntent memory it =
            NiuMetaL1Vault.PauseIntent({alertId: "x", validAfter: uint64(vm.getBlockTimestamp()), validBefore: uint64(vm.getBlockTimestamp() + 600)});
        bytes memory csPause = _cosign(0, cA, 129, vault.pauseIntentBodyHash(it));
        vm.expectRevert(NiuMetaPauseAuthority.PA_BadSignature.selector);
        ge.queue(p, csPause);
        // G10-L3 regression: the SAME governance body signed under the stop (pause) DST is refused
        bytes memory csStopDst = _cosign(0, cA, 129, h);
        vm.expectRevert(NiuMetaPauseAuthority.PA_BadSignature.selector);
        ge.queue(p, csStopDst);
    }

    /// @dev Keep-alive to committee C on shard 0, then promote it: A becomes PREVIOUS (stop rights only).
    function _handOffToC() internal returns (NiuMetaBatchAtm.Endpoint memory eA) {
        eA = ends[0];
        NiuMetaBatchAtm.Endpoint memory eC = NiuMetaBatchAtm.Endpoint({
            epoch: 2, committeeRoot: cC.root, pkRoot: cC.pkRoot, startHeight: 2000, startTime: uint64(vm.getBlockTimestamp())
        });
        _ka0(eC, ends[0].startHeight);
        vm.warp(vm.getBlockTimestamp() + 6 hours);
        NiuMetaBatchAtm.Endpoint memory e3 = NiuMetaBatchAtm.Endpoint({
            epoch: 3, committeeRoot: cB.root, pkRoot: cB.pkRoot, startHeight: 3000, startTime: uint64(vm.getBlockTimestamp())
        });
        _ka0(e3, 2000);
        assertEq(atm.committeeRole(0, sts[0], eA), 2);
        assertEq(atm.committeeRole(0, sts[0], eC), 1);
        ends[0] = eC;
    }

    function _ka0(NiuMetaBatchAtm.Endpoint memory e2, uint64 prevH) internal {
        NiuMetaBatchAtm.AnchorView memory v0 = codec.unpackAnchor(sts[0]);
        bytes32 effNow = v0.pendCommit != bytes32(0) && vm.getBlockTimestamp() >= v0.pendReadyAt ? v0.pendCommit : v0.effCommit;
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
    }

    function test_previousCommittee_cannotGovern_effectiveCan() public {
        NiuMetaBatchAtm.Endpoint memory eA = _handOffToC();
        NiuMetaGovernanceExecutor.Action memory a = _act(0, 1, 1, address(vault), NOARG);
        bytes32 h = this.hashOf(a);
        NiuMetaBatchAtm.Endpoint memory eC = ends[0];
        ends[0] = eA;
        bytes memory csA = _cosignG(0, cA, 129, h);
        ends[0] = eC;
        vm.expectRevert(NiuMetaGovernanceExecutor.GE_CommitteeNotAcceptable.selector);
        ge.queue(a, csA);
        ge.queue(a, _cosignG(0, cC, 99, h));
        assertTrue(vault.paused());
    }

    function test_pendingCommittee_cannotGovern() public {
        NiuMetaBatchAtm.Endpoint memory eC = NiuMetaBatchAtm.Endpoint({
            epoch: 2, committeeRoot: cC.root, pkRoot: cC.pkRoot, startHeight: 2000, startTime: uint64(vm.getBlockTimestamp())
        });
        _ka0(eC, ends[0].startHeight);
        NiuMetaGovernanceExecutor.Action memory a = _act(0, 1, 1, address(vault), NOARG);
        NiuMetaBatchAtm.Endpoint memory eA = ends[0];
        ends[0] = eC;
        bytes memory cs = _cosignG(0, cC, 129, this.hashOf(a));
        ends[0] = eA;
        vm.expectRevert(NiuMetaGovernanceExecutor.GE_CommitteeNotAcceptable.selector);
        ge.queue(a, cs);
    }

    // ── shape / target ───────────────────────────────────────────────────────

    function test_wrongTarget_badKind_badArg() public {
        bytes32 any = bytes32(uint256(1));
        NiuMetaGovernanceExecutor.Action[8] memory bad = [
            _act(0, 1, 2, address(atm), NOARG), // unpause → atm
            _act(0, 1, 4, address(vault), NOARG), // unfreeze → vault
            _act(0, 1, 5, address(0x1234), NOARG), // unhalt → not the atm
            _act(0, 1, 0, address(vault), NOARG), // kind 0
            _act(0, 1, 6, address(vault), NOARG), // kind 6
            _act(0, 1, 1, address(vault), any), // pause with arg
            _act(0, 1, 4, address(atm), bytes32(uint256(40))), // unfreeze shard 40
            _act(0, 1, 3, address(vault), bytes32(uint256(1) << 160)) // proposeAtm high bits
        ];
        bytes4[8] memory errs = [
            NiuMetaGovernanceExecutor.GE_BadTarget.selector,
            NiuMetaGovernanceExecutor.GE_BadTarget.selector,
            NiuMetaGovernanceExecutor.GE_BadTarget.selector,
            NiuMetaGovernanceExecutor.GE_BadKind.selector,
            NiuMetaGovernanceExecutor.GE_BadKind.selector,
            NiuMetaGovernanceExecutor.GE_BadArg.selector,
            NiuMetaGovernanceExecutor.GE_BadArg.selector,
            NiuMetaGovernanceExecutor.GE_BadArg.selector
        ];
        for (uint256 i = 0; i < 8; i++) {
            bytes memory cs = _cosignG(0, cA, 99, this.hashOf(bad[i]));
            vm.expectRevert(errs[i]);
            ge.queue(bad[i], cs);
        }
        NiuMetaGovernanceExecutor.Action memory z = _act(0, 1, 3, address(vault), NOARG);
        bytes memory czs = _cosignG(0, cA, 99, this.hashOf(z));
        vm.expectRevert(NiuMetaGovernanceExecutor.GE_BadArg.selector);
        ge.queue(z, czs);
    }

    function test_noGenericCall_noEth() public {
        (bool ok,) = address(ge).call(abi.encodeWithSignature("pause()"));
        assertFalse(ok);
        (ok,) = address(ge).call{value: 1}("");
        assertFalse(ok);
        (ok,) = address(ge).call(hex"deadbeef");
        assertFalse(ok);
        // only the executor is governance
        vm.expectRevert(NiuMetaL1Vault.L1V_NotGovernance.selector);
        vault.pause();
    }

    // ── the four timelocked powers end to end ────────────────────────────────

    function test_unpause_shortfallAck_bound() public {
        usdc.mint(address(this), 100e6);
        usdc.approve(address(vault), 100e6);
        vault.deposit(100e6, bytes32(uint256(7)));
        // issuer seizes 10 USDC from the vault ⇒ shortfall 10e6; invariant check pauses
        deal(address(usdc), address(vault), 90e6);
        assertTrue(vault.checkInvariant());
        NiuMetaGovernanceExecutor.Action memory small = _act(0, 1, 2, address(vault), bytes32(uint256(9e6)));
        _queueBy(small, cA, 99);
        NiuMetaGovernanceExecutor.Action memory ok = _act(0, 2, 2, address(vault), bytes32(uint256(10e6)));
        _queueBy(ok, cA, 99);
        vm.warp(vm.getBlockTimestamp() + 3 days);
        vm.expectRevert(NiuMetaGovernanceExecutor.GE_ShortfallExceedsAck.selector);
        ge.execute(small);
        ge.execute(ok);
        assertFalse(vault.paused());
        assertEq(vault.shortfallAck(), 10e6);
    }

    function test_proposeAtm_goesThroughVaultTimelock_andRH1() public {
        NiuMetaBatchAtm.Endpoint[] memory es = new NiuMetaBatchAtm.Endpoint[](1);
        uint16[] memory shards = new uint16[](1);
        es[0] = ends[1];
        shards[0] = 0;
        NiuMetaBatchAtm newAtm = new NiuMetaBatchAtm(_params(address(vault)), shards, es);
        NiuMetaGovernanceExecutor.Action memory a = _act(0, 1, 3, address(vault), bytes32(uint256(uint160(address(newAtm)))));
        _queueBy(a, cA, 99);
        vm.warp(vm.getBlockTimestamp() + 3 days);
        ge.execute(a);
        assertEq(vault.pendingAtm(), address(newAtm));
        // R-H1 unchanged: a 44 / 129 threshold pause voids the first proposal at the vault
        _thresholdPause("void-1", 44);
        vm.warp(vm.getBlockTimestamp() + 3 days);
        vm.expectRevert(NiuMetaL1Vault.L1V_ProposalInvalidatedByPause.selector);
        vault.executeAtm();
        // re-proposal (new seq) — second void needs 66; a 44..65 pause keeps it
        NiuMetaGovernanceExecutor.Action memory b = _act(0, 2, 3, address(vault), bytes32(uint256(uint160(address(newAtm)))));
        _queueBy(b, cA, 99);
        vm.warp(vm.getBlockTimestamp() + 3 days);
        ge.execute(b);
        _thresholdPause("keep", 65);
        vm.warp(vm.getBlockTimestamp() + 3 days);
        vault.executeAtm();
        assertEq(vault.atm(), address(newAtm));
    }

    function test_unfreeze_and_staleTargetAfterAtmSwap() public {
        _freeze(1);
        assertTrue(atm.isFrozen(1));
        NiuMetaGovernanceExecutor.Action memory a = _act(0, 1, 4, address(atm), bytes32(uint256(1)));
        _queueBy(a, cA, 99);
        vm.warp(vm.getBlockTimestamp() + 3 days);
        ge.execute(a);
        assertFalse(atm.isFrozen(1));
        // queue another unfreeze, then swap the atm: the queued action can no longer execute
        _freeze(1);
        NiuMetaGovernanceExecutor.Action memory b = _act(0, 2, 4, address(atm), bytes32(uint256(1)));
        _queueBy(b, cA, 99);
        uint16[] memory shards = new uint16[](1);
        NiuMetaBatchAtm.Endpoint[] memory es = new NiuMetaBatchAtm.Endpoint[](1);
        es[0] = ends[0];
        NiuMetaBatchAtm newAtm = new NiuMetaBatchAtm(_params(address(vault)), shards, es);
        NiuMetaGovernanceExecutor.Action memory p = _act(0, 3, 3, address(vault), bytes32(uint256(uint160(address(newAtm)))));
        _queueBy(p, cA, 99);
        vm.warp(vm.getBlockTimestamp() + 3 days);
        ge.execute(p);
        vm.warp(vm.getBlockTimestamp() + 3 days);
        vault.executeAtm();
        vm.expectRevert(NiuMetaGovernanceExecutor.GE_BadTarget.selector);
        ge.execute(b);
    }

    function test_unhalt() public {
        // R2-b halt bit (slot 0 bit 240) set as if a halt-flagged proof had been accepted
        bytes32 s0 = vm.load(address(atm), bytes32(0));
        vm.store(address(atm), bytes32(0), s0 | bytes32(uint256(1) << 240));
        assertTrue(atm.halted());
        NiuMetaGovernanceExecutor.Action memory a = _act(0, 1, 5, address(atm), NOARG);
        _queueBy(a, cA, 99);
        vm.warp(vm.getBlockTimestamp() + 3 days);
        ge.execute(a);
        assertFalse(atm.halted());
        assertEq(atm.lastUnhaltAt(), vm.getBlockTimestamp());
    }

    function test_targetRevert_isRetryable() public {
        // the vault is short at execution time ⇒ the UNPAUSE reverts; after a top-up it executes
        usdc.mint(address(this), 100e6);
        usdc.approve(address(vault), 100e6);
        vault.deposit(100e6, bytes32(uint256(7)));
        deal(address(usdc), address(vault), 99e6);
        assertTrue(vault.checkInvariant());
        NiuMetaGovernanceExecutor.Action memory a = _act(0, 1, 2, address(vault), NOARG);
        _queueBy(a, cA, 99);
        vm.warp(vm.getBlockTimestamp() + 3 days);
        vm.expectRevert(NiuMetaGovernanceExecutor.GE_ShortfallExceedsAck.selector);
        ge.execute(a);
        deal(address(usdc), address(vault), 100e6);
        ge.execute(a);
        assertFalse(vault.paused());
    }

    /// @dev G10-M1 regression: every stop kind bumps its nonce; a lift names the nonce it lifts.
    function test_G10M1_nonces_bumpOnEveryStop() public {
        uint256 v0 = vault.stopNonce();
        _thresholdPause("n1", 44);
        assertEq(vault.stopNonce(), v0 + 1);
        _thresholdPause("n2", 44); // already paused: still a new stop act
        assertEq(vault.stopNonce(), v0 + 2);
        _queueBy(_act(0, 1, 1, address(vault), NOARG), cA, 99); // governance pause
        assertEq(vault.stopNonce(), v0 + 3);
        _freeze(1);
        vm.warp(vm.getBlockTimestamp() + 1); // fresh alert id
        _freeze(1);
        assertEq(atm.freezeNonce(1), 2);
        assertEq(atm.freezeNonce(0), 0);
        // a lift naming a stale nonce is refused already at queue
        NiuMetaGovernanceExecutor.Action memory stale = _act(0, 2, 4, address(atm), bytes32(uint256(1)));
        stale.nonce = 1;
        bytes memory cs = _cosignG(0, cA, 99, this.hashOf(stale));
        vm.expectRevert(NiuMetaGovernanceExecutor.GE_StaleStop.selector);
        ge.queue(stale, cs);
    }

    /// @dev G10-M1 regression: a queued UNHALT is stale once a newer halt transition happened.
    function test_G10M1_staleUnhalt_refused() public {
        bytes32 s0 = vm.load(address(atm), bytes32(0));
        vm.store(address(atm), bytes32(0), s0 | bytes32(uint256(1) << 240));
        vm.store(address(atm), bytes32(uint256(13)), bytes32(uint256(1))); // haltNonce = 1 (halt #1)
        NiuMetaGovernanceExecutor.Action memory a = _act(0, 1, 5, address(atm), NOARG);
        assertEq(a.nonce, 1);
        _queueBy(a, cA, 99);
        vm.store(address(atm), bytes32(uint256(13)), bytes32(uint256(2))); // as if halt #2 replaced it
        vm.warp(vm.getBlockTimestamp() + 3 days);
        vm.expectRevert(NiuMetaGovernanceExecutor.GE_StaleStop.selector);
        ge.execute(a);
    }

    /// @dev G10-L2 regression: PROPOSE_ATM binds the candidate's code hash and config hash.
    function test_G10L2_proposeAtm_bindsCode() public {
        uint16[] memory shards = new uint16[](1);
        NiuMetaBatchAtm.Endpoint[] memory es = new NiuMetaBatchAtm.Endpoint[](1);
        es[0] = ends[0];
        NiuMetaBatchAtm newAtm = new NiuMetaBatchAtm(_params(address(vault)), shards, es);
        bytes32 arg = bytes32(uint256(uint160(address(newAtm))));
        NiuMetaGovernanceExecutor.Action memory wrongCode = _act(0, 1, 3, address(vault), arg);
        wrongCode.codeHash = keccak256("other code");
        NiuMetaGovernanceExecutor.Action memory wrongCfg = _act(0, 2, 3, address(vault), arg);
        wrongCfg.configHash = keccak256("other config");
        NiuMetaGovernanceExecutor.Action memory zero = _act(0, 3, 3, address(vault), arg);
        zero.configHash = bytes32(0);
        bytes memory cz = _cosignG(0, cA, 99, this.hashOf(zero));
        vm.expectRevert(NiuMetaGovernanceExecutor.GE_BadArg.selector);
        ge.queue(zero, cz);
        _queueBy(wrongCode, cA, 99);
        _queueBy(wrongCfg, cA, 99);
        vm.warp(vm.getBlockTimestamp() + 3 days);
        vm.expectRevert(NiuMetaGovernanceExecutor.GE_AtmCodeMismatch.selector);
        ge.execute(wrongCode);
        vm.expectRevert(NiuMetaGovernanceExecutor.GE_AtmCodeMismatch.selector);
        ge.execute(wrongCfg);
        assertEq(vault.pendingAtm(), address(0));
    }

    /// @dev G10-L1 regression: a higher seq can only jump ahead once every skipped record is dead.
    function test_G10L1_seqJump_onlyOverDeadRecords() public {
        NiuMetaGovernanceExecutor.Action memory first = _act(0, 1, 1, address(vault), NOARG);
        _queueBy(first, cA, 99);
        NiuMetaGovernanceExecutor.Action memory third = _act(0, 3, 4, address(atm), bytes32(uint256(1)));
        third.prevValidUntil = uint64(vm.getBlockTimestamp() + 7 days); // seq 2 still queueable
        bytes memory c3 = _cosignG(0, cA, 99, this.hashOf(third));
        vm.expectRevert(NiuMetaGovernanceExecutor.GE_SeqGap.selector);
        ge.queue(third, c3);
        vm.warp(uint256(third.prevValidUntil) + 1); // seq 2 dead ⇒ the jump is allowed (third still valid)
        third.validUntil = uint64(vm.getBlockTimestamp() + 1 days);
        _queueBy(third, cA, 99);
        assertEq(ge.lastSeq(0), 3);
    }

    // ── normative body hash (shared golden vector with NiuMeta L3) ───────────

    function test_bodyHash_layout_and_golden() public view {
        NiuMetaGovernanceExecutor.Action memory a = _act(0, 7, 3, address(vault), bytes32(uint256(0x33)));
        a.nonce = 0;
        a.prevValidUntil = 5;
        assertEq(
            this.hashOf(a),
            keccak256(
                abi.encode(
                    keccak256("NiuMeta_EthL1GovAction_v2"), uint256(1), address(ge), address(vault), uint16(0), uint64(7), uint8(3),
                    address(vault), bytes32(uint256(0x33)), uint64(0), a.codeHash, a.configHash, uint64(5), a.validUntil
                )
            )
        );
        // fixed-input vector v2, mirrored in `mc_bridge::eth_l1::gov_action` tests
        bytes32 g = keccak256(
            abi.encode(
                keccak256("NiuMeta_EthL1GovAction_v2"),
                uint256(1),
                address(0x1111111111111111111111111111111111111111),
                address(0x2222222222222222222222222222222222222222),
                uint16(3),
                uint64(7),
                uint8(3),
                address(0x2222222222222222222222222222222222222222),
                bytes32(uint256(uint160(address(0x3333333333333333333333333333333333333333)))),
                uint64(0),
                bytes32(0x4444444444444444444444444444444444444444444444444444444444444444),
                bytes32(0x5555555555555555555555555555555555555555555555555555555555555555),
                uint64(1_899_000_000),
                uint64(1_900_000_000)
            )
        );
        assertEq(g, GOLDEN);
        assertEq(keccak256(gauth.dst()), keccak256("NIUMETA_ETH_L1_GOV_V1_20261109_BLS_SIG"));
        assertEq(keccak256(auth.dst()), keccak256(auth.DST()));
    }

    bytes32 internal constant GOLDEN = 0x970aac5b3e69a6c276720903c8346bd6c59f86584b911a734465768cc3314271;

    // ── gas ──────────────────────────────────────────────────────────────────

    function test_gas_queue_99_129() public {
        uint256[2] memory ns = [uint256(99), 129];
        for (uint256 k = 0; k < 2; k++) {
            NiuMetaGovernanceExecutor.Action memory a = _act(0, uint64(k + 1), 4, address(atm), bytes32(uint256(1)));
            bytes memory cs = _cosignG(0, cA, ns[k], this.hashOf(a));
            uint256 g = gasleft();
            ge.queue(a, cs);
            g -= gasleft();
            emit log_named_uint(real ? "queue gas (real EIP-2537), signers" : "queue gas (MOCK precompiles), signers", ns[k]);
            emit log_named_uint("  gas", g);
            emit log_named_uint("  cosign calldata bytes", cs.length);
        }
    }
}
