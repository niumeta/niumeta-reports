// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {AnchorCodecHarness} from "./mocks/AnchorCodecHarness.sol";
import {NiuMetaBatchAtmLens} from "../../src/Ethereum/NiuMetaBatchAtmLens.sol";
import {Test, Vm} from "forge-std/Test.sol";
import {NiuMetaBatchAtm} from "../../src/Ethereum/NiuMetaBatchAtm.sol";
import {
    BatchAtmMockSP1,
    BatchAtmMockRiscZero,
    BatchAtmMockUSDC,
    BatchAtmMockVault,
    BatchAtmMockGuardAuthority,
    BatchAtmMockGovernance
} from "./mocks/BatchAtmMocks.sol";

abstract contract BatchAtmBase is Test {
    AnchorCodecHarness internal codec = new AnchorCodecHarness();
    NiuMetaBatchAtmLens internal lens = new NiuMetaBatchAtmLens();
    NiuMetaBatchAtm internal atm;
    BatchAtmMockSP1 internal sp1;
    BatchAtmMockRiscZero internal r0;
    BatchAtmMockUSDC internal usdc;
    BatchAtmMockVault internal vault;
    BatchAtmMockGuardAuthority internal auth;
    BatchAtmMockGovernance internal gov;

    bytes32 internal constant BATCH_VKEY = keccak256("NiuMeta_WithdrawalBatch_guest_vkey_test");
    bytes32 internal constant KA_VKEY = keccak256("NiuMeta_KeepAlive_guest_vkey_test");
    /// @dev D-26 RISC Zero image ids (batch / keep-alive guests, independent implementations).
    bytes32 internal constant BATCH_IMAGE = keccak256("NiuMeta_WithdrawalBatch_r0_image_test");
    bytes32 internal constant KA_IMAGE = keccak256("NiuMeta_KeepAlive_r0_image_test");
    bytes internal constant R0OK = "r0ok";
    bytes32 internal constant NET = keccak256("NiuMeta_test_network");
    uint256 internal constant LARGE = 10_000e6;
    uint256 internal constant CAP0 = 1_000_000e6;
    uint256 internal constant CAP_STEP = 100_000e6;
    uint256 internal constant CAP_FINAL = 5_000_000e6;
    uint256 internal constant HCAP0 = 100_000e6;
    uint256 internal constant HCAP_STEP = 10_000e6;
    uint256 internal constant HCAP_FINAL = 500_000e6;
    uint256 internal constant MIN_OUT = 1e6;
    uint256 internal constant PRIORITY = 1 hours; // D-20
    uint256 internal constant M = 3;
    /// @dev C-7 TVL-ratio cap PLACEHOLDER (12.5 %, the old Atm value); real value pending C-8.
    uint256 internal constant TVL_BPS = 1250;
    address internal keeper = address(0xBEEF);

    mapping(uint16 => NiuMetaBatchAtm.AnchorState) internal cur; // packed (C-15), as passed to the atm
    mapping(uint16 => NiuMetaBatchAtm.AnchorView) internal curV; // unpacked view of `cur`
    /// @dev C-12: non-zero ⇒ `_pv` / `_kaPv` use this prev_start_height instead of the true one.
    uint64 internal prevHeightOverride;
    bool internal prevHeightOverrideSet;
    mapping(uint16 => mapping(uint64 => NiuMetaBatchAtm.Endpoint)) internal eps;
    NiuMetaBatchAtm.BatchMeta internal lastMeta;
    /// @dev G-1: claimNotAfter given to test leaves (0 ⇒ now + 30 d, the guest maximum).
    uint64 internal leafNotAfter;
    /// @dev R2-a / R2-b status fields put into batch / keep-alive pv v3 (defaults: S never binds, no halt).
    uint256 internal pvSealed = 1e30;
    uint256 internal pvFlags;
    /// @dev 0 ⇒ status_time = now.
    uint64 internal pvStatusTime;

    /// @dev via_ir may cache `block.timestamp` inside one test function across vm.warp.
    function _now() internal view returns (uint256) {
        return vm.getBlockTimestamp();
    }

    function setUp() public virtual {
        vm.chainId(1);
        vm.warp(1_800_000_000);
        _deploy(1);
    }

    function _params() internal view returns (NiuMetaBatchAtm.Params memory p) {
        p.sp1Verifier = address(sp1);
        p.batchProgramVKey = BATCH_VKEY;
        p.keepAliveProgramVKey = KA_VKEY;
        p.riscZeroVerifier = address(r0);
        p.batchImageId = BATCH_IMAGE;
        p.keepAliveImageId = KA_IMAGE;
        p.chainId = block.chainid;
        p.networkId = NET;
        p.vault = address(vault);
        p.guardAuthority = address(auth);
        p.governance = address(gov);
        p.claimDelay = 1 hours;
        p.anchorDelay = 6 hours; // G-3′ / U-1
        p.largeClaimDelay = 1 days;
        p.largeThreshold = LARGE;
        p.d13SlopeBps = 10_000;
        p.unbondingSafetyMargin = 1 days;
        p.priorityWindow = PRIORITY;
        p.dailyCapInitial = CAP0;
        p.dailyCapStep = CAP_STEP;
        p.dailyCapFinal = CAP_FINAL;
        p.hourlyCapInitial = HCAP0;
        p.hourlyCapStep = HCAP_STEP;
        p.hourlyCapFinal = HCAP_FINAL;
        p.minWithdrawal = MIN_OUT;
        p.tvlCapBps = TVL_BPS;
    }

    /// @dev Params whose hourly cap equals the daily cap (isolates daily-cap behaviour).
    function _paramsHourlyEqDaily() internal view returns (NiuMetaBatchAtm.Params memory p) {
        p = _params();
        p.hourlyCapInitial = CAP0;
        p.hourlyCapStep = CAP_STEP;
        p.hourlyCapFinal = CAP_FINAL;
    }

    /// @dev Redeploy only the atm (same mocks) with params `p` and point the mock vault at it.
    function _redeployAtm(NiuMetaBatchAtm.Params memory p) internal {
        // M-1 (audit 2026-11-11): the genesis anchor ages from its endpoint's start time, so a replacement
        // atm is built from the CURRENT committee endpoint (as `DeployEthL1.checkGenesisFresh` requires)
        if (eps[0][1].committeeRoot != bytes32(0)) eps[0][1].startTime = uint64(_now());
        _deployAtm(1, p);
        vault.setAtm(address(atm));
    }

    function _deploy(uint16 nShards) internal {
        sp1 = new BatchAtmMockSP1();
        r0 = new BatchAtmMockRiscZero();
        usdc = new BatchAtmMockUSDC();
        vault = new BatchAtmMockVault(address(usdc));
        auth = new BatchAtmMockGuardAuthority(M);
        gov = new BatchAtmMockGovernance();
        _deployAtm(nShards, _params());
        vault.setAtm(address(atm));
        usdc.mint(address(vault), 1_000_000_000e6);
    }

    function _deployAtm(uint16 nShards, NiuMetaBatchAtm.Params memory p) internal {
        uint16[] memory shards = new uint16[](nShards);
        NiuMetaBatchAtm.Endpoint[] memory ends = new NiuMetaBatchAtm.Endpoint[](nShards);
        for (uint16 i = 0; i < nShards; i++) {
            shards[i] = i;
            ends[i] = _ep(i, 1);
        }
        vm.recordLogs();
        atm = new NiuMetaBatchAtm(p, shards, ends);
        _absorb(vm.getRecordedLogs());
    }

    // ── endpoints / anchors ──────────────────────────────────────────────────

    /// @dev Endpoint of committee epoch `e` on `shard`; start time fixed at first use (≤ now).
    function _ep(uint16 shard, uint64 e) internal returns (NiuMetaBatchAtm.Endpoint memory r) {
        r = eps[shard][e];
        if (r.committeeRoot == bytes32(0)) {
            r = NiuMetaBatchAtm.Endpoint({
                epoch: e,
                committeeRoot: keccak256(abi.encode("committee", shard, e)),
                pkRoot: keccak256(abi.encode("pkroot", shard, e)),
                startHeight: e * 1000,
                startTime: uint64(_now())
            });
            eps[shard][e] = r;
        }
    }

    /// @dev Effective anchor a prover would build on right now (lazy promotion predicted).
    function _effNow(uint16 shard) internal view returns (bytes32) {
        NiuMetaBatchAtm.AnchorView memory s = curV[shard];
        if (s.pendCommit != bytes32(0) && _now() >= s.pendReadyAt) return s.pendCommit;
        return s.effCommit;
    }

    /// @dev C-12: start height of the endpoint a prover would build on right now.
    function _effHeightNow(uint16 shard) internal view returns (uint64) {
        if (prevHeightOverrideSet) return prevHeightOverride;
        NiuMetaBatchAtm.AnchorView memory s = curV[shard];
        uint64 e = (s.pendCommit != bytes32(0) && _now() >= s.pendReadyAt) ? s.pendEpoch : s.effEpoch;
        return eps[shard][e].startHeight;
    }

    function _absorb(Vm.Log[] memory logs) internal {
        for (uint256 i = 0; i < logs.length; i++) {
            if (logs[i].emitter != address(atm) && address(atm) != address(0)) continue;
            if (logs[i].topics[0] == NiuMetaBatchAtm.AnchorUpdated.selector) {
                uint16 s = uint16(uint256(logs[i].topics[1]));
                cur[s] = abi.decode(logs[i].data, (NiuMetaBatchAtm.AnchorState));
                curV[s] = codec.unpackAnchor(cur[s]);
            } else if (logs[i].topics[0] == NiuMetaBatchAtm.BatchSubmitted.selector) {
                (NiuMetaBatchAtm.BatchMeta memory m,,) =
                    abi.decode(logs[i].data, (NiuMetaBatchAtm.BatchMeta, uint256, address));
                lastMeta = m;
            }
        }
    }

    // ── leaves / merkle ──────────────────────────────────────────────────────

    function _leaves(uint256 n, uint128 amt, uint128 maxFee, uint256 salt)
        internal
        view
        returns (NiuMetaBatchAtm.Leaf[] memory ls)
    {
        uint64 na = leafNotAfter == 0 ? uint64(_now() + 30 days) : leafNotAfter; // ≤ status_time + CLAIM_WINDOW
        ls = new NiuMetaBatchAtm.Leaf[](n);
        for (uint256 i = 0; i < n; i++) {
            ls[i] = NiuMetaBatchAtm.Leaf({
                index: uint32(i),
                withdrawalId: keccak256(abi.encode("outbox", salt, i)),
                recipient: address(uint160(uint256(keccak256(abi.encode("rcpt", salt, i))))),
                amount: amt,
                maxFee: maxFee,
                claimNotAfter: na
            });
        }
    }

    function _leafHash(uint16 shard, uint64 seq, NiuMetaBatchAtm.Leaf memory l) internal pure returns (bytes32) {
        return keccak256(
            abi.encode(
                keccak256("NiuMeta_EthWithdrawLeaf_v2"),
                shard,
                seq,
                l.index,
                l.withdrawalId,
                l.recipient,
                l.amount,
                l.maxFee,
                l.claimNotAfter
            )
        );
    }

    function _depth(uint256 n) internal pure returns (uint256 d) {
        uint256 x = 1;
        while (x < n) {
            x <<= 1;
            d++;
        }
    }

    function _tree(uint16 shard, uint64 seq, NiuMetaBatchAtm.Leaf[] memory ls)
        internal
        pure
        returns (bytes32 root, bytes32[][] memory proofs)
    {
        uint256 d = _depth(ls.length);
        uint256 width = 1 << d;
        bytes32[] memory level = new bytes32[](width);
        for (uint256 i = 0; i < ls.length; i++) {
            level[i] = _leafHash(shard, seq, ls[i]);
        }
        proofs = new bytes32[][](ls.length);
        for (uint256 i = 0; i < ls.length; i++) {
            proofs[i] = new bytes32[](d);
        }
        for (uint256 lv = 0; lv < d; lv++) {
            for (uint256 i = 0; i < ls.length; i++) {
                proofs[i][lv] = level[(i >> lv) ^ 1];
            }
            bytes32[] memory next = new bytes32[](level.length / 2);
            for (uint256 j = 0; j < next.length; j++) {
                next[j] = keccak256(abi.encodePacked(level[2 * j], level[2 * j + 1]));
            }
            level = next;
        }
        root = level[0];
    }

    function _flat(bytes32[][] memory proofs, uint256 from, uint256 n) internal pure returns (bytes32[] memory f) {
        uint256 d = n == 0 ? 0 : proofs[from].length;
        f = new bytes32[](n * d);
        for (uint256 k = 0; k < n; k++) {
            for (uint256 i = 0; i < d; i++) {
                f[k * d + i] = proofs[from + k][i];
            }
        }
    }

    // ── public values ────────────────────────────────────────────────────────

    struct PvIn {
        uint16 shard;
        uint64 seq;
        bytes32 prev;
        NiuMetaBatchAtm.Endpoint end;
        bytes32 root;
        uint256 count;
        uint256 total;
        address feeR;
    }

    /// @dev Batch pv v3 (P3-A §10.3, 23 words).
    function _pv(PvIn memory x) internal view returns (bytes memory) {
        bytes memory a = abi.encode(
            keccak256("NiuMeta_EthWithdrawBatch_v3"),
            uint256(0x0301),
            block.chainid,
            NET,
            address(atm),
            x.shard,
            x.seq,
            x.prev,
            _effHeightNow(x.shard), // C-12 prev_start_height
            x.end.epoch,
            x.end.committeeRoot,
            x.end.pkRoot
        );
        bytes memory b = abi.encode(
            x.end.startHeight,
            x.end.startTime,
            x.root,
            x.count,
            x.total,
            x.feeR,
            pvSealed,
            pvFlags,
            uint256(12_345), // status_height
            pvStatusTime == 0 ? _now() : uint256(pvStatusTime),
            atm.policyDigest()
        );
        return bytes.concat(a, b);
    }

    function _sum(NiuMetaBatchAtm.Leaf[] memory ls) internal pure returns (uint256 t) {
        for (uint256 i = 0; i < ls.length; i++) {
            t += ls[i].amount;
        }
    }

    /// @dev Build + approve the pv for a batch from the predicted effective anchor.
    function _batchPv(uint16 shard, uint64 seq, uint64 epoch, NiuMetaBatchAtm.Leaf[] memory ls, address feeR)
        internal
        returns (bytes memory pv, bytes32[][] memory proofs)
    {
        bytes32 root;
        (root, proofs) = _tree(shard, seq, ls);
        pv = _pv(PvIn(shard, seq, _effNow(shard), _ep(shard, epoch), root, ls.length, _sum(ls), feeR));
        sp1.approve(BATCH_VKEY, pv);
        r0.approve(BATCH_IMAGE, pv);
    }

    function _submit(uint16 shard, uint64 seq, uint64 epoch, NiuMetaBatchAtm.Leaf[] memory ls, address feeR)
        internal
        returns (NiuMetaBatchAtm.BatchMeta memory m, bytes32[][] memory proofs)
    {
        bytes memory pv;
        (pv, proofs) = _batchPv(shard, seq, epoch, ls, feeR);
        vm.recordLogs();
        atm.submitBatch("ok", R0OK, pv, cur[shard]);
        _absorb(vm.getRecordedLogs());
        m = lastMeta;
    }

    /// @dev keep-alive v3 status fields (default: S = 0 never raises, no halt).
    uint256 internal kaSealed;
    uint256 internal kaFlags;
    /// @dev 0 ⇒ status_time = now.
    uint64 internal kaStatusTime;
    /// @dev 0 ⇒ derive committee_unchanged honestly from the roots; 1 / 2 ⇒ force 0 / 1 (adversarial).
    uint256 internal kaUnchangedOverride;

    /// @dev Honest guest output: 1 iff the end committee equals the committee the prover builds on.
    function _committeeUnchanged(uint16 shard, NiuMetaBatchAtm.Endpoint memory e) internal view returns (uint256) {
        if (kaUnchangedOverride != 0) return kaUnchangedOverride - 1;
        NiuMetaBatchAtm.AnchorView memory s = curV[shard];
        uint64 ep = (s.pendCommit != bytes32(0) && _now() >= s.pendReadyAt) ? s.pendEpoch : s.effEpoch;
        NiuMetaBatchAtm.Endpoint memory b = eps[shard][ep];
        return (b.committeeRoot == e.committeeRoot && b.pkRoot == e.pkRoot) ? 1 : 0;
    }

    function _kaPv(uint16[] memory shards, uint64[] memory epochs) internal returns (bytes memory pv) {
        pv = abi.encodePacked(
            keccak256("NiuMeta_EthAnchorKeepAlive_v3"),
            bytes32(uint256(0x0302)),
            bytes32(block.chainid),
            NET,
            bytes32(uint256(uint160(address(atm)))),
            bytes32(shards.length)
        );
        for (uint256 i = 0; i < shards.length; i++) {
            NiuMetaBatchAtm.Endpoint memory e = _ep(shards[i], epochs[i]);
            pv = abi.encodePacked(
                pv,
                bytes32(uint256(shards[i])),
                _effNow(shards[i]),
                bytes32(uint256(_effHeightNow(shards[i]))), // C-12 prev_start_height
                bytes32(uint256(e.epoch)),
                e.committeeRoot,
                e.pkRoot,
                bytes32(uint256(e.startHeight)),
                bytes32(uint256(e.startTime)),
                bytes32(kaSealed),
                bytes32(kaFlags),
                bytes32(kaStatusTime == 0 ? _now() : uint256(kaStatusTime)),
                bytes32(_committeeUnchanged(shards[i], e))
            );
        }
        sp1.approve(KA_VKEY, pv);
        r0.approve(KA_IMAGE, pv);
    }

    function _states(uint16[] memory shards) internal view returns (NiuMetaBatchAtm.AnchorState[] memory sts) {
        sts = new NiuMetaBatchAtm.AnchorState[](shards.length);
        for (uint256 i = 0; i < shards.length; i++) {
            sts[i] = cur[shards[i]];
        }
    }

    function _keepAlive(uint16[] memory shards, uint64[] memory epochs) internal {
        bytes memory pv = _kaPv(shards, epochs);
        NiuMetaBatchAtm.AnchorState[] memory sts = _states(shards);
        vm.recordLogs();
        atm.keepAlive("ok", R0OK, pv, sts);
        _absorb(vm.getRecordedLogs());
    }

    function _keepAlive1(uint16 shard, uint64 epoch) internal {
        uint16[] memory s = new uint16[](1);
        uint64[] memory e = new uint64[](1);
        s[0] = shard;
        e[0] = epoch;
        _keepAlive(s, e);
    }

    // ── guard helpers ────────────────────────────────────────────────────────

    function _intent(uint8 action, uint16 shard, bytes32 target, uint64 targetSeq, bytes32 alertId)
        internal
        view
        returns (NiuMetaBatchAtm.GuardIntent memory it)
    {
        it = NiuMetaBatchAtm.GuardIntent({
            alertId: alertId,
            validAfter: uint64(_now() - 10),
            validBefore: uint64(_now() + 600),
            action: action,
            shard: shard,
            target: target,
            targetSeq: targetSeq
        });
    }

    function _sigs(NiuMetaBatchAtm.GuardIntent memory it, uint256 n) internal view returns (bytes[] memory s) {
        bytes32 body = lens.guardIntentBodyHash(atm, it);
        s = new bytes[](n);
        for (uint256 i = 0; i < n; i++) {
            s[i] = abi.encode(body, bytes("NiuMeta_L1BatchAtmGuardCoSign_v1"));
        }
    }

    /// @dev Mock co-signature by committee of `signingShard` (role = `auth.role()`).
    function _cosign(NiuMetaBatchAtm.GuardIntent memory it, uint16 signingShard) internal view returns (bytes memory) {
        return abi.encode(_sigs(it, M), signingShard);
    }

    function _guard(NiuMetaBatchAtm.GuardIntent memory it, NiuMetaBatchAtm.BatchMeta memory m) internal {
        vm.recordLogs();
        atm.guardWithThreshold(it, _cosign(it, it.shard), cur[it.shard], m);
        _absorb(vm.getRecordedLogs());
    }
}
