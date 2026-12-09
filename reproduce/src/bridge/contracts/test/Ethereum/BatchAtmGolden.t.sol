// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {AnchorCodecHarness} from "./mocks/AnchorCodecHarness.sol";
import {NiuMetaBatchAtmLens} from "../../src/Ethereum/NiuMetaBatchAtmLens.sol";
import {Test, Vm} from "forge-std/Test.sol";
import {NiuMetaBatchAtm} from "../../src/Ethereum/NiuMetaBatchAtm.sol";
import {NiuMetaPauseAuthority} from "../../src/Ethereum/NiuMetaPauseAuthority.sol";
import {
    BatchAtmMockSP1, BatchAtmMockRiscZero, BatchAtmMockUSDC, BatchAtmMockVault, BatchAtmMockGuardAuthority, BatchAtmMockGovernance
} from "./mocks/BatchAtmMocks.sol";

/// Cross-stack byte-for-byte check (P3-A guest golden vectors, SP1 6.10.0 executor output, public
/// values v3 — P3-A §10, regenerated 2026-11-09 by commit 3500aaca3; keep-alive vectors
/// regenerated for the 12-word entry (§10.4 in-place revision) and cross-checked against the RISC Zero
/// executor, eth-r0/diff-sp1-r0.sh): feeds the guest-produced public
/// values into the real NiuMetaBatchAtm (mock SP1 / RISC Zero verifiers) and claims every leaf.
/// Fixtures are copies of `niumeta-zk-public/programs/eth-v10/{withdrawal-batch,keepalive}/fixtures/*`
/// (copied here because foundry fs_permissions only cover this directory); regenerate both together.
/// The pause-authority pkRoot (P3-A §10.2) is recomputed on-chain from the guest's EIP-2537 keys.
contract BatchAtmGoldenTest is Test {
    AnchorCodecHarness internal codec = new AnchorCodecHarness();
    NiuMetaBatchAtmLens internal lens = new NiuMetaBatchAtmLens();
    bytes32 constant BATCH_VKEY = bytes32(uint256(0xabc));
    bytes32 constant KA_VKEY = bytes32(uint256(0xdef));
    // D-26: RISC Zero image ids (independent guests). The journal the RISC Zero guest commits MUST be
    // byte-identical to the SP1 public values, so the same fixture pv is approved under sha256(pv).
    bytes32 constant BATCH_IMAGE = bytes32(uint256(0xa11));
    bytes32 constant KA_IMAGE = bytes32(uint256(0xa12));
    string constant dir = "test/Ethereum/fixtures/guest";
    BatchAtmMockSP1 sp1;
    BatchAtmMockRiscZero r0;
    BatchAtmMockVault vault;
    BatchAtmMockUSDC usdc;
    NiuMetaPauseAuthority pa;

    function setUp() public {
        vm.chainId(1);
        sp1 = new BatchAtmMockSP1();
        r0 = new BatchAtmMockRiscZero();
        usdc = new BatchAtmMockUSDC();
        vault = new BatchAtmMockVault(address(usdc));
        usdc.mint(address(vault), 1e15);
        pa = new NiuMetaPauseAuthority();
    }

    function _ep(string memory j, string memory k) internal pure returns (NiuMetaBatchAtm.Endpoint memory e) {
        e.epoch = uint64(vm.parseJsonUint(j, string.concat(k, ".epoch")));
        e.committeeRoot = vm.parseJsonBytes32(j, string.concat(k, ".committeeRoot"));
        e.pkRoot = vm.parseJsonBytes32(j, string.concat(k, ".pkRoot"));
        e.startHeight = uint64(vm.parseJsonUint(j, string.concat(k, ".startHeight")));
        e.startTime = uint64(vm.parseJsonUint(j, string.concat(k, ".startTime")));
    }

    /// @dev Deploys at the fixture's `policy.deployedAt` with the C-8 leaf policy the guest was given
    ///      (P3-A §10.8; batch fixtures carry it, keep-alive / activation fixtures use the same values).
    function _deploy(string memory j, uint16[] memory shards, NiuMetaBatchAtm.Endpoint[] memory ends)
        internal returns (NiuMetaBatchAtm atm)
    {
        string memory pj = vm.readFile(string.concat(dir, "/batch_b1_h0.json"));
        NiuMetaBatchAtm.Params memory p;
        p.sp1Verifier = address(sp1);
        p.batchProgramVKey = BATCH_VKEY;
        p.keepAliveProgramVKey = KA_VKEY;
        p.riscZeroVerifier = address(r0);
        p.batchImageId = BATCH_IMAGE;
        p.keepAliveImageId = KA_IMAGE;
        p.chainId = 1;
        p.networkId = vm.parseJsonBytes32(j, ".networkId");
        // E-4: network_id = keccak256(abi.encodePacked("NiuMeta", genesis_hash))
        assertEq(p.networkId, keccak256(abi.encodePacked("NiuMeta", vm.parseJsonBytes32(j, ".genesisHash"))), "networkId def");
        p.vault = address(vault);
        p.guardAuthority = address(new BatchAtmMockGuardAuthority(3));
        p.governance = address(new BatchAtmMockGovernance());
        p.claimDelay = 1 hours;
        p.anchorDelay = 6 hours;
        p.largeClaimDelay = 1 days;
        p.largeThreshold = 1e30;
        p.d13SlopeBps = 10_000;
        p.unbondingSafetyMargin = 1 days;
        p.priorityWindow = 1 hours;
        p.dailyCapInitial = 1e24; p.dailyCapStep = 1e24; p.dailyCapFinal = 1e24;
        p.hourlyCapInitial = vm.parseUint(vm.parseJsonString(pj, ".policy.hourlyCapInitial"));
        p.hourlyCapStep = vm.parseUint(vm.parseJsonString(pj, ".policy.hourlyCapStep"));
        p.hourlyCapFinal = vm.parseUint(vm.parseJsonString(pj, ".policy.hourlyCapFinal"));
        p.minWithdrawal = vm.parseUint(vm.parseJsonString(pj, ".policy.minWithdrawal"));
        p.tvlCapBps = 1250;
        address at = vm.parseJsonAddress(j, ".atm");
        vm.warp(vm.parseJsonUint(pj, ".policy.deployedAt"));
        deployCodeTo("NiuMetaBatchAtm.sol:NiuMetaBatchAtm", abi.encode(p, shards, ends), at);
        atm = NiuMetaBatchAtm(at);
        vault.setAtm(at);
        assertEq(uint64(vm.parseJsonUint(pj, ".policy.claimWindow")), uint64(30 days));
        assertEq(atm.policyDigest(), vm.parseJsonBytes32(pj, ".policyDigest"), "policy digest (P3-A 10.8)");
    }

    function _genesisState(NiuMetaBatchAtm atm, uint16 shard, NiuMetaBatchAtm.Endpoint memory e)
        internal view returns (NiuMetaBatchAtm.AnchorState memory)
    {
        NiuMetaBatchAtm.AnchorView memory sv;
        sv.effCommit = lens.anchorCommitOf(atm, shard, e);
        sv.effEpoch = e.epoch;
        sv.effTime = uint64(atm.deployedAt());
        return codec.packAnchor(sv);
    }

    function _pv(string memory name) internal view returns (bytes memory) {
        return vm.parseBytes(vm.readLine(string.concat(dir, "/", name, ".pv.hex")));
    }

    function _batch(string memory name) internal returns (NiuMetaBatchAtm atm) {
        string memory j = vm.readFile(string.concat(dir, "/", name, ".json"));
        bytes memory pv = _pv(name);
        assertEq(pv.length, 736, "pv length"); // v3: 23 words
        uint16 shard = uint16(vm.parseJsonUint(j, ".shard"));
        NiuMetaBatchAtm.Endpoint memory prev = _ep(j, ".prev");
        NiuMetaBatchAtm.Endpoint memory end = _ep(j, ".end");
        uint16[] memory shards = new uint16[](1); shards[0] = shard;
        NiuMetaBatchAtm.Endpoint[] memory ends = new NiuMetaBatchAtm.Endpoint[](1); ends[0] = prev;
        atm = _deploy(j, shards, ends);
        vm.warp(end.startTime + 600);
        assertEq(lens.anchorCommitOf(atm, shard, prev), vm.parseJsonBytes32(j, ".prevAnchor"), "anchorCommitOf(prev)");
        assertEq(lens.anchorCommitOf(atm, shard, end), vm.parseJsonBytes32(j, ".endAnchor"), "anchorCommitOf(end)");
        _checkPkRoot(j, ".endCommittee", end.pkRoot);

        NiuMetaBatchAtm.AnchorState memory st = _genesisState(atm, shard, prev);
        sp1.approve(BATCH_VKEY, pv);
        r0.approveDigest(BATCH_IMAGE, _journalDigest(name, pv));
        vm.recordLogs();
        atm.submitBatch("ok", "r0ok", pv, st);
        uint256 sMax = atm.shardSealed(shard);
        assertEq(sMax, vm.parseUint(vm.parseJsonString(j, ".status.sealedTotal")), "R2-a sealed total");
        if (vm.parseJsonUint(j, ".status.flags") == 1) {
            assertTrue(atm.halted(), "R2-b halt");
            assertEq(
                atm.batchCommit(lens.batchKey(atm, shard, uint64(vm.parseJsonUint(j, ".batchSeq")))),
                keccak256("NiuMeta_EthWithdrawBatch_VOIDED")
            );
            return atm;
        }
        NiuMetaBatchAtm.BatchMeta memory m;
        Vm.Log[] memory logs = vm.getRecordedLogs();
        for (uint256 i = 0; i < logs.length; i++) {
            if (logs[i].topics[0] == NiuMetaBatchAtm.BatchSubmitted.selector) {
                (m,,) = abi.decode(logs[i].data, (NiuMetaBatchAtm.BatchMeta, uint256, address));
            }
        }
        assertEq(m.leafRoot, vm.parseJsonBytes32(j, ".leafRoot"));
        vm.warp(block.timestamp + 3 days);
        uint256 n = vm.parseJsonUint(j, ".leafCount");
        uint64 seq = uint64(vm.parseJsonUint(j, ".batchSeq"));
        for (uint256 i = 0; i < n; i++) {
            string memory k = string.concat(".leaves[", vm.toString(i), "]");
            NiuMetaBatchAtm.Leaf memory l = NiuMetaBatchAtm.Leaf({
                index: uint32(vm.parseJsonUint(j, string.concat(k, ".index"))),
                withdrawalId: vm.parseJsonBytes32(j, string.concat(k, ".withdrawalId")),
                recipient: vm.parseJsonAddress(j, string.concat(k, ".recipient")),
                amount: uint128(vm.parseUint(vm.parseJsonString(j, string.concat(k, ".amount")))),
                maxFee: uint128(vm.parseUint(vm.parseJsonString(j, string.concat(k, ".maxFee")))),
                claimNotAfter: uint64(vm.parseJsonUint(j, string.concat(k, ".claimNotAfter")))
            });
            assertEq(this.leafHashExt(atm, shard, seq, l), vm.parseJsonBytes32(j, string.concat(k, ".leafHash")), "leafHashOf");
            // G-7: the guest only admits leaves within the per-leaf bound at its status time
            assertLe(l.amount, _leafCap(atm, vm.parseJsonUint(j, ".status.time")), "leaf cap");
            bytes32[] memory path = vm.parseJsonBytes32Array(j, string.concat(k, ".path"));
            vm.warp(block.timestamp + 1 hours); // one leaf per hourly window (C-8 hourly cap is real here)
            atm.claim(m, l, 0, path);
        }
    }

    /// @dev P3-A §10.2 pkRoot: leaf i = keccak256(EIP-2537 key i); recomputed with the authority.
    function _checkPkRoot(string memory j, string memory k, bytes32 want) internal view {
        bytes[] memory keys = vm.parseJsonBytesArray(j, string.concat(k, ".eip2537Keys"));
        assertEq(keys.length, 129);
        bytes32[] memory leaves = new bytes32[](129);
        for (uint256 i = 0; i < 129; i++) {
            assertEq(keys[i].length, 128);
            leaves[i] = pa.pkLeaf(keys[i]);
        }
        assertEq(pa.pkRootOfLeaves(leaves), want, "pkRoot (guest) == pkRoot (authority)");
        assertEq(vm.parseJsonBytes32(j, string.concat(k, ".pkRoot")), want);
    }

    /// @dev D-26 golden: `fixtures/d26/journal_sha256.json` holds sha256 of each `guest/*.pv.hex`
    ///      computed OUTSIDE Solidity (python hashlib over the hex-decoded bytes), kept apart from the
    ///      guest-copied fixtures so those stay byte-identical to `niumeta-zk-public`. The RISC Zero
    ///      guest's journal digest MUST equal it (journal == SP1 public values byte for byte); the mock
    ///      approves only this external digest, so a contract-side digest other than sha256(pv) fails.
    function _journalDigest(string memory name, bytes memory pv) internal view returns (bytes32 d) {
        string memory jj = vm.readFile("test/Ethereum/fixtures/d26/journal_sha256.json");
        d = vm.parseJsonBytes32(jj, string.concat(".", name));
        assertEq(sha256(pv), d, "journal digest == sha256(pv)");
    }

    function leafHashExt(NiuMetaBatchAtm atm, uint16 s, uint64 q, NiuMetaBatchAtm.Leaf calldata l)
        external view returns (bytes32)
    {
        return lens.leafHashOf(atm, s, q, l);
    }

    function _keepalive(string memory name) internal returns (NiuMetaBatchAtm atm) {
        string memory j = vm.readFile(string.concat(dir, "/", name, ".json"));
        bytes memory pv = _pv(name);
        uint256 n = 0;
        while (vm.keyExistsJson(j, string.concat(".entries[", vm.toString(n), "]"))) n++;
        assertEq(pv.length, (6 + 12 * n) * 32, "keepalive pv length"); // v3 (revised): 12 words / entry
        uint16[] memory shards = new uint16[](n);
        NiuMetaBatchAtm.Endpoint[] memory ends = new NiuMetaBatchAtm.Endpoint[](n);
        NiuMetaBatchAtm.AnchorState[] memory sts = new NiuMetaBatchAtm.AnchorState[](n);
        for (uint256 i = 0; i < n; i++) {
            string memory k = string.concat(".entries[", vm.toString(i), "]");
            shards[i] = uint16(vm.parseJsonUint(j, string.concat(k, ".shard")));
            ends[i] = _ep(j, string.concat(k, ".prev"));
            // §10.4 +10 status_time / +11 committee_unchanged as emitted by the guest
            uint256 base = (6 + 12 * i) * 32;
            assertEq(uint256(bytes32(_slice32(pv, base + 10 * 32))), vm.parseJsonUint(j, string.concat(k, ".status.time")), "+10 status_time");
            assertEq(
                uint256(bytes32(_slice32(pv, base + 11 * 32))),
                vm.parseJsonBool(j, string.concat(k, ".committeeUnchanged")) ? 1 : 0,
                "+11 committee_unchanged"
            );
        }
        atm = _deploy(j, shards, ends);
        vm.warp(_ep(j, ".entries[0].end").startTime + 600);
        for (uint256 i = 0; i < n; i++) {
            string memory k = string.concat(".entries[", vm.toString(i), "]");
            sts[i] = _genesisState(atm, shards[i], ends[i]);
            assertEq(sts[i].effCommit, vm.parseJsonBytes32(j, string.concat(k, ".prevAnchor")));
            assertEq(lens.anchorCommitOf(atm, shards[i], _ep(j, string.concat(k, ".end"))), vm.parseJsonBytes32(j, string.concat(k, ".endAnchor")));
        }
        sp1.approve(KA_VKEY, pv);
        r0.approveDigest(KA_IMAGE, _journalDigest(name, pv));
        atm.keepAlive("ok", "r0ok", pv, sts);
        for (uint256 i = 0; i < n; i++) {
            string memory k = string.concat(".entries[", vm.toString(i), "]");
            uint256 sMax = atm.shardSealed(shards[i]);
            assertEq(sMax, vm.parseUint(vm.parseJsonString(j, string.concat(k, ".status.sealedTotal"))));
        }
    }

    function _activation(string memory name) internal {
        string memory j = vm.readFile(string.concat(dir, "/", name, ".json"));
        bytes memory pv = _pv(name);
        assertEq(pv.length, 14 * 32, "activation pv length");
        uint16 sponsor = uint16(vm.parseJsonUint(j, ".sponsorShard"));
        uint16 shard = uint16(vm.parseJsonUint(j, ".shard"));
        uint16[] memory shards = new uint16[](1); shards[0] = sponsor;
        NiuMetaBatchAtm.Endpoint[] memory ends = new NiuMetaBatchAtm.Endpoint[](1);
        ends[0] = _ep(j, ".sponsorPrev");
        NiuMetaBatchAtm atm = _deploy(j, shards, ends);
        NiuMetaBatchAtm.Endpoint memory e = _ep(j, ".end");
        vm.warp(e.startTime + 600);
        assertEq(lens.anchorCommitOf(atm, sponsor, ends[0]), vm.parseJsonBytes32(j, ".sponsorPrevAnchor"));
        assertEq(lens.anchorCommitOf(atm, shard, e), vm.parseJsonBytes32(j, ".endAnchor"));
        _checkPkRoot(j, ".newCommittee", e.pkRoot);
        sp1.approve(KA_VKEY, pv);
        r0.approveDigest(KA_IMAGE, _journalDigest(name, pv));
        NiuMetaBatchAtm.AnchorState memory empty;
        atm.activateShard("ok", "r0ok", pv, _genesisState(atm, sponsor, ends[0]), empty);
        assertTrue(atm.anchorHash(shard) != bytes32(0), "new shard has a pending anchor");
    }

    function test_batch_b1_h0() public { _batch("batch_b1_h0"); }
    function test_batch_b10_h0() public { _batch("batch_b10_h0"); }
    function test_batch_b50_h0() public { _batch("batch_b50_h0"); }
    function test_batch_b1_h1() public { _batch("batch_b1_h1"); }
    function test_batch_b10_h1() public { _batch("batch_b10_h1"); }
    function test_batch_b50_h1() public { _batch("batch_b50_h1"); }
    function test_batch_b1_h3() public { _batch("batch_b1_h3"); }
    function test_batch_b10_h3() public { _batch("batch_b10_h3"); }
    function test_batch_b50_h3() public { _batch("batch_b50_h3"); }
    function test_batch_b10_h1_sameroot() public { _batch("batch_b10_h1_sameroot"); }
    function test_batch_b10_h0_halt() public { _batch("batch_b10_h0_halt"); }
    function test_keepalive_s1_h1() public { _keepalive("keepalive_s1_h1"); }
    function test_keepalive_s1_h3() public { _keepalive("keepalive_s1_h3"); }
    function test_keepalive_s3_h1() public { _keepalive("keepalive_s3_h1"); }
    function test_keepalive_s1_h1_sameroot() public { _keepalive("keepalive_s1_h1_sameroot"); }
    function test_keepalive_s1_h0_statusOnly() public { _keepalive("keepalive_s1_h0"); }
    function test_keepalive_s1_h0_halt() public {
        NiuMetaBatchAtm atm = _keepalive("keepalive_s1_h0_halt");
        assertTrue(atm.halted(), "R2-b halt from a 0-hop keep-alive");
    }
    function test_activation_h0() public { _activation("activation_h0"); }
    function test_activation_h1() public { _activation("activation_h1"); }

    function _slice32(bytes memory b, uint256 off) internal pure returns (bytes32 w) {
        assembly ("memory-safe") {
            w := mload(add(add(b, 0x20), off))
        }
    }

    /// @dev P3-A §10.8 per-leaf bound (guest side), mirrored for tests.
    function _leafCap(NiuMetaBatchAtm a, uint256 niuTime) internal view returns (uint256) {
        uint256 d = niuTime >= a.deployedAt() ? (niuTime - a.deployedAt()) / 1 days : 0;
        return lens.hourlyCapOf(a, d == 0 ? 0 : d - 1);
    }
}
