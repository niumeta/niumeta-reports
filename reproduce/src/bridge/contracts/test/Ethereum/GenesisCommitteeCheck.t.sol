// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {DeployEthL1} from "../../script/DeployEthL1.s.sol";
import {Blake3, EthL1GenesisCommittee} from "../../script/EthL1GenesisCommittee.sol";
import {NiuMetaBatchAtm, NiuMetaAnchorCodec} from "../../src/Ethereum/NiuMetaBatchAtm.sol";
import {RealCommitteeKit} from "./RealCommitteeKit.sol";
import {MockG1Add} from "./PauseAuthority.t.sol";

/// @dev External wrapper so `vm.expectRevert` sees the library's revert reasons.
contract GenesisCheckCaller {
    function check(bytes32 cr, bytes32 pr, bytes[] memory pks, bytes32[] memory ps, bytes[] memory pops)
        external
        view
    {
        EthL1GenesisCommittee.check(cr, pr, pks, ps, pops);
    }

    function blake3(bytes memory d) external pure returns (bytes32) {
        return Blake3.hash(d);
    }

    function compress(bytes memory pk) external pure returns (bytes memory) {
        return EthL1GenesisCommittee.compress(pk);
    }
}

/// @notice Audit M-1 (2026-11-11): deploy-time genesis trust root.
///         (1) `DeployEthL1.checkGenesisCommittee` recomputes BOTH genesis commitments from the 129 keys —
///             BLAKE3 `committeeRoot` over canonical compressed keys, keccak `pkRoot` — and verifies every PoP;
///             any mismatch, non-canonical order, rogue / identity key or bad PoP refuses the deployment.
///         (2) `checkGenesisFresh`: the genesis endpoint must be the current one (start time ≤ now, ≤ 2 h old).
///         (3) atm constructor: the genesis anchor ages from the committee start time (clamped ≤ now), so an
///             old committee cannot be life-extended by a late deployment.
///         BLAKE3 known answers: reference implementation (python `blake3` 1.0.9, input byte i = i mod 251, the
///         official test-vector pattern; 1024-byte value equals the official vector).
contract GenesisCommitteeCheckTest is RealCommitteeKit {
    address internal constant SP1 = 0xc3c6dDDAc8829b233Dc6536Ec024775a57b0AF2A;
    address internal constant R0 = 0x8c915b5071206C6E328BC18529586c513408aB3b;
    address internal constant USDC = 0xA0b86991c6218b36c1d19D4a2e9Eb0cE3606eB48;

    GenesisCheckCaller internal k;
    DeployEthL1 internal s;

    function setUp() public {
        vm.chainId(1);
        vm.warp(1_800_000_000);
        k = new GenesisCheckCaller();
        if (!_hasBls()) {
            require(!vm.envOr("NIUMETA_REQUIRE_EIP2537", false), "EIP-2537 required: run with --evm-version prague");
            vm.etch(address(0x0b), address(new MockG1Add()).code);
        }
        vm.etch(SP1, vm.parseBytes(vm.readFile("test/Ethereum/mocks/mainnet/SP1VerifierPlonk_v6.1.0_0xc3c6dDDA.runtime.hex")));
        vm.etch(R0, vm.parseBytes(vm.readFile("test/Ethereum/mocks/mainnet/RiscZeroGroth16Verifier_0x8c915b50.runtime.hex")));
        vm.etch(USDC, hex"fe");
        s = new DeployEthL1();
    }

    function _pattern(uint256 n) internal pure returns (bytes memory d) {
        d = new bytes(n);
        for (uint256 i = 0; i < n; i++) {
            d[i] = bytes1(uint8(i % 251));
        }
    }

    function test_blake3_knownAnswers() public view {
        uint256[15] memory ns = [uint256(0), 1, 63, 64, 65, 1023, 1024, 1025, 2048, 2049, 3072, 4096, 5120, 6192, 8193];
        bytes32[15] memory want = [
            bytes32(0xaf1349b9f5f9a1a6a0404dea36dcc9499bcb25c9adc112b7cc9a93cae41f3262),
            0x2d3adedff11b61f14c886e35afa036736dcd87a74d27b5c1510225d0f592e213,
            0xe9bc37a594daad83be9470df7f7b3798297c3d834ce80ba85d6e207627b7db7b,
            0x4eed7141ea4a5cd4b788606bd23f46e212af9cacebacdc7d1f4c6dc7f2511b98,
            0xde1e5fa0be70df6d2be8fffd0e99ceaa8eb6e8c93a63f2d8d1c30ecb6b263dee,
            0x10108970eeda3eb932baac1428c7a2163b0e924c9a9e25b35bba72b28f70bd11,
            0x42214739f095a406f3fc83deb889744ac00df831c10daa55189b5d121c855af7,
            0xd00278ae47eb27b34faecf67b4fe263f82d5412916c1ffd97c8cb7fb814b8444,
            0xe776b6028c7cd22a4d0ba182a8bf62205d2ef576467e838ed6f2529b85fba24a,
            0x5f4d72f40d7a5f82b15ca2b2e44b1de3c2ef86c426c95c1af0b6879522563030,
            0xb98cb0ff3623be03326b373de6b9095218513e64f1ee2edd2525c7ad1e5cffd2,
            0x015094013f57a5277b59d8475c0501042c0b642e531b0a1c8f58d2163229e969,
            0x9cadc15fed8b5d854562b26a9536d9707cadeda9b143978f319ab34230535833,
            0xeed34423623ca678d397fc132f00f2fbe218fca7967d09fe284042c8c558142f,
            0xbab6c09cb8ce8cf459261398d2e7aef35700bf488116ceb94a36d0f5f1b7bc3b
        ];
        for (uint256 i = 0; i < ns.length; i++) {
            assertEq(k.blake3(_pattern(ns[i])), want[i]);
        }
    }

    /// @dev ZCash / IETF compressed encodings of ±G1 generator.
    function test_compress_knownAnswers() public view {
        bytes memory g = G1_GEN;
        assertEq(
            k.compress(g),
            hex"97f1d3a73197d7942695638c4fa9ac0fc3688c4f9774b905a14e3a3f171bac586c55e83ff97a1aeffb3af00adb22c6bb"
        );
        bytes memory negG =
            hex"0000000000000000000000000000000017f1d3a73197d7942695638c4fa9ac0fc3688c4f9774b905a14e3a3f171bac586c55e83ff97a1aeffb3af00adb22c6bb00000000000000000000000000000000114d1d6855d545a8aa7d76c8cf2e21f267816aef1db507c96655b9d5caac42364e6f38ba0ecb751bad54dcd6b939c2ca";
        assertEq(
            k.compress(negG),
            hex"b7f1d3a73197d7942695638c4fa9ac0fc3688c4f9774b905a14e3a3f171bac586c55e83ff97a1aeffb3af00adb22c6bb"
        );
    }

    function _gen(RealCommittee memory c) internal view returns (DeployEthL1.Genesis memory g) {
        g.networkId = keccak256(abi.encodePacked("NiuMeta", keccak256("test genesis")));
        g.end = NiuMetaBatchAtm.Endpoint({
            epoch: 7,
            committeeRoot: c.committeeRoot,
            pkRoot: c.pkRoot,
            startHeight: 7000,
            startTime: uint64(vm.getBlockTimestamp() - 30 minutes)
        });
    }

    function _dc(RealCommittee memory c) internal pure returns (DeployEthL1.GenesisCommittee memory d) {
        d.keys = c.pks;
        d.principals = c.principals;
        d.pops = c.pops;
    }

    function _copy(bytes[] memory a) internal pure returns (bytes[] memory b) {
        b = new bytes[](a.length);
        for (uint256 i = 0; i < a.length; i++) {
            b[i] = a[i];
        }
    }

    function test_m1_genuineCommittee_passes_andFileRoundTrip() public {
        _requireBls();
        RealCommittee memory c = _realCommittee(11);
        DeployEthL1.Genesis memory g = _gen(c);
        s.checkGenesisCommittee(g, _dc(c));
        s.checkGenesisFresh(g);
        // the environment file path used by run() / verify()
        string memory key = "genesisCommittee";
        vm.serializeBytes(key, "keys", c.pks);
        vm.serializeBytes32(key, "principals", c.principals);
        string memory json = vm.serializeBytes(key, "pops", c.pops);
        string memory dir = string.concat(vm.projectRoot(), "/broadcast");
        vm.createDir(dir, true);
        string memory path = string.concat(dir, "/test-genesis-committee.json");
        vm.writeJson(json, path);
        vm.setEnv("NIUMETA_GENESIS_COMMITTEE", path);
        DeployEthL1.GenesisCommittee memory f = s.genesisCommitteeFromEnv();
        assertEq(keccak256(abi.encode(f)), keccak256(abi.encode(_dc(c))), "file round trip");
        s.checkGenesisCommittee(g, f);
        vm.removeFile(path);
    }

    function test_m1_mismatchedRoots_refused() public {
        _requireBls();
        RealCommittee memory c = _realCommittee(11);
        RealCommittee memory other = _realCommittee(12);
        // pkRoot of another key set (the audit's M-1 scenario: committeeRoot and pkRoot from different sets)
        vm.expectRevert(bytes("genesis: pkRoot != keccak tree(keys)"));
        k.check(c.committeeRoot, other.pkRoot, c.pks, c.principals, c.pops);
        vm.expectRevert(bytes("genesis: committeeRoot != BLAKE3(keys)"));
        k.check(other.committeeRoot, c.pkRoot, c.pks, c.principals, c.pops);
        // keys of the other set presented for this set's roots
        vm.expectRevert(bytes("genesis: committeeRoot != BLAKE3(keys)"));
        k.check(c.committeeRoot, c.pkRoot, other.pks, other.principals, other.pops);
        // the script entry point refuses the same way
        DeployEthL1.Genesis memory g = _gen(c);
        g.end.pkRoot = other.pkRoot;
        vm.expectRevert(bytes("genesis: pkRoot != keccak tree(keys)"));
        s.checkGenesisCommittee(g, _dc(c));
    }

    function test_m1_nonCanonicalOrder_and_size_refused() public {
        _requireBls();
        RealCommittee memory c = _realCommittee(11);
        bytes[] memory sw = _copy(c.pks);
        (sw[3], sw[4]) = (sw[4], sw[3]);
        vm.expectRevert(bytes("genesis: keys not strictly ascending (canonical order)"));
        k.check(c.committeeRoot, c.pkRoot, sw, c.principals, c.pops);
        bytes[] memory dup = _copy(c.pks);
        dup[5] = dup[4];
        vm.expectRevert(bytes("genesis: keys not strictly ascending (canonical order)"));
        k.check(c.committeeRoot, c.pkRoot, dup, c.principals, c.pops);
        bytes[] memory short = new bytes[](128);
        for (uint256 i = 0; i < 128; i++) {
            short[i] = c.pks[i];
        }
        vm.expectRevert(bytes("genesis: committee must have 129 keys / principals / PoPs"));
        k.check(c.committeeRoot, c.pkRoot, short, c.principals, c.pops);
    }

    function test_m1_badPoP_refused() public {
        _requireBls();
        RealCommittee memory c = _realCommittee(11);
        // another member's PoP
        bytes[] memory pops = _copy(c.pops);
        (pops[0], pops[1]) = (pops[1], pops[0]);
        vm.expectRevert(bytes("genesis: PoP invalid"));
        k.check(c.committeeRoot, c.pkRoot, c.pks, c.principals, pops);
        // PoP for another principal
        bytes32[] memory ps = new bytes32[](129);
        for (uint256 i = 0; i < 129; i++) {
            ps[i] = c.principals[i];
        }
        ps[77] = keccak256("someone else");
        vm.expectRevert(bytes("genesis: PoP invalid"));
        k.check(c.committeeRoot, c.pkRoot, c.pks, ps, c.pops);
        // identity PoP
        pops = _copy(c.pops);
        pops[128] = new bytes(256);
        vm.expectRevert(bytes("genesis: PoP invalid"));
        k.check(c.committeeRoot, c.pkRoot, c.pks, c.principals, pops);
        // a key-only signature over the PoP message with the GOVERNANCE DST is not a PoP
        pops = _copy(c.pops);
        pops[9] = _g2mul(
            EthL1GenesisCommittee.hashToG2(
                EthL1GenesisCommittee.popMessage(c.principals[9]), bytes("NIUMETA_ETH_L1_GOV_V1_20261109_BLS_SIG")
            ),
            c.sks[9]
        );
        vm.expectRevert(bytes("genesis: PoP invalid"));
        k.check(c.committeeRoot, c.pkRoot, c.pks, c.principals, pops);
        // zero principal
        ps[77] = bytes32(0);
        vm.expectRevert(bytes("genesis: zero principal"));
        k.check(c.committeeRoot, c.pkRoot, c.pks, ps, c.pops);
    }

    /// @notice The K-11 / M-1 attack: one rogue key r = x·G − Σ_{i≠j} pk_i makes the 129-key aggregate x·G, so
    ///         its holder alone could forge a full governance co-signature. Without the secret of r no PoP exists.
    function test_m1_rogueKey_refused() public {
        _requireBls();
        RealCommittee memory c = _realCommittee(11);
        uint256 j = 64;
        // r = x·G − Σ_{i≠j} pk_i  (computed with the honest secrets here only to build the point)
        uint256 x = 0x1234567;
        uint256 sum;
        for (uint256 i = 0; i < 129; i++) {
            if (i != j) sum = addmod(sum, c.sks[i], BLS_R);
        }
        uint256 rogueSk = addmod(x, BLS_R - sum, BLS_R);
        bytes[] memory pks = _copy(c.pks);
        pks[j] = _g1mul(rogueSk);
        // a PoP made with a DIFFERENT key (the attacker does not know rogueSk in reality) does not verify
        bytes[] memory pops = _copy(c.pops);
        pops[j] = c.pops[j];
        bytes32 pr = EthL1GenesisCommittee.pkRoot(pks);
        // order may break with the replaced key; check the PoP rule on its own
        assertFalse(EthL1GenesisCommittee.popOk(pks[j], c.principals[j], pops[j]), "rogue key has no PoP");
        assertTrue(EthL1GenesisCommittee.popOk(c.pks[j], c.principals[j], c.pops[j]), "honest PoP verifies");
        assertTrue(pr != c.pkRoot);
    }

    function test_m1_genesisFreshness() public {
        DeployEthL1.Genesis memory g;
        g.end.startTime = uint64(vm.getBlockTimestamp());
        s.checkGenesisFresh(g);
        g.end.startTime = uint64(vm.getBlockTimestamp() - 2 hours);
        s.checkGenesisFresh(g);
        g.end.startTime = uint64(vm.getBlockTimestamp() - 2 hours - 1);
        vm.expectRevert(bytes("genesis: endpoint older than 2 h"));
        s.checkGenesisFresh(g);
        g.end.startTime = uint64(vm.getBlockTimestamp() + 1);
        vm.expectRevert(bytes("genesis: start time in the future"));
        s.checkGenesisFresh(g);
    }

    function _anchor(NiuMetaBatchAtm a, DeployEthL1.Genesis memory g, uint64 effTime)
        internal
        view
        returns (NiuMetaBatchAtm.AnchorState memory)
    {
        NiuMetaBatchAtm.AnchorView memory v;
        v.effCommit = keccak256(
            abi.encode(
                a.ANCHOR_COMMIT_TAG(),
                g.networkId,
                uint16(0),
                g.end.epoch,
                g.end.committeeRoot,
                g.end.pkRoot,
                g.end.startHeight,
                g.end.startTime
            )
        );
        v.effEpoch = g.end.epoch;
        v.effTime = effTime;
        return NiuMetaAnchorCodec.packAnchor(v);
    }

    /// @notice atm constructor: genesis anchor age = now − start time (old committee: no life extension);
    ///         a future start time is clamped to the deployment time; the script's `check` agrees.
    function test_m1_atmGenesisAnchor_agesFromStartTime() public {
        DeployEthL1.Genesis memory g;
        g.networkId = keccak256("net");
        g.end = NiuMetaBatchAtm.Endpoint({
            epoch: 3,
            committeeRoot: keccak256("cr"),
            pkRoot: keccak256("pr"),
            startHeight: 3000,
            startTime: uint64(vm.getBlockTimestamp() - 5 days)
        });
        DeployEthL1.Deployed memory d = s.deploy(address(s), g);
        NiuMetaBatchAtm a = NiuMetaBatchAtm(d.atm);
        NiuMetaBatchAtm.AnchorState memory st = _anchor(a, g, g.end.startTime);
        assertEq(keccak256(abi.encode(st)), a.anchorHash(0), "effTime = start time");
        s.check(d, g);
        assertEq(a.committeeRole(0, st, g.end), 1, "5-day-old committee still effective");
        // the committee's fence ends maxAnchorAge + anchorDelay after its START, not after the deployment
        vm.warp(g.end.startTime + a.maxAnchorAge() + a.anchorDelay());
        assertEq(a.committeeRole(0, st, g.end), 1);
        vm.warp(g.end.startTime + a.maxAnchorAge() + a.anchorDelay() + 1);
        assertEq(a.committeeRole(0, st, g.end), 0, "no life extension by a late deployment");
    }

    function test_m1_atmGenesisAnchor_tooOldIsDeadOnArrival_futureClamped() public {
        DeployEthL1.Genesis memory g;
        g.networkId = keccak256("net");
        g.end = NiuMetaBatchAtm.Endpoint({
            epoch: 3,
            committeeRoot: keccak256("cr"),
            pkRoot: keccak256("pr"),
            startHeight: 3000,
            startTime: uint64(vm.getBlockTimestamp() - 14 days)
        });
        DeployEthL1.Deployed memory d = s.deploy(address(s), g);
        NiuMetaBatchAtm a = NiuMetaBatchAtm(d.atm);
        NiuMetaBatchAtm.AnchorState memory st = _anchor(a, g, g.end.startTime);
        assertEq(keccak256(abi.encode(st)), a.anchorHash(0));
        assertEq(a.committeeRole(0, st, g.end), 0, "older than the age fence: no stop / governance right");
        // future start time ⇒ clamped to the deployment time
        g.end.startTime = uint64(vm.getBlockTimestamp() + 1 days);
        d = s.deploy(address(s), g);
        a = NiuMetaBatchAtm(d.atm);
        assertEq(keccak256(abi.encode(_anchor(a, g, uint64(vm.getBlockTimestamp())))), a.anchorHash(0));
        s.check(d, g);
    }
}
