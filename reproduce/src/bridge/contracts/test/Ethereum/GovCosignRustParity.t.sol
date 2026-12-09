// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;
import {MIN_DEPOSIT_USDC6} from "./L1VaultMocks.sol";

// Rust parity (CI): NiuMeta Rust (mc_bridge::eth_l1::gov_cosign) calldata against the REAL
// vault / atm / pause authority / governance executor with real EIP-2537 (evm_version = prague).
import {Test} from "forge-std/Test.sol";
import {AnchorCodecHarness} from "./mocks/AnchorCodecHarness.sol";
import {NiuMetaBatchAtmLens} from "../../src/Ethereum/NiuMetaBatchAtmLens.sol";
import {NiuMetaPauseAuthority} from "../../src/Ethereum/NiuMetaPauseAuthority.sol";
import {NiuMetaBatchAtm} from "../../src/Ethereum/NiuMetaBatchAtm.sol";
import {NiuMetaL1Vault} from "../../src/Ethereum/NiuMetaL1Vault.sol";
import {NiuMetaGovernanceExecutor} from "../../src/Ethereum/NiuMetaGovernanceExecutor.sol";
import {NiuMetaGovernanceAuthority} from "../../src/Ethereum/NiuMetaGovernanceAuthority.sol";
import {BatchAtmMockSP1, BatchAtmMockRiscZero} from "./mocks/BatchAtmMocks.sol";
import {L1VaultMockFiatToken} from "./L1VaultMocks.sol";

contract GovCosignRustParityTest is Test {
    // BLS12-381 G1 generator (EIP-2537 encoding); G1ADD(G,G) answers only on a Prague EVM.
    bytes internal constant G1 =
        hex"0000000000000000000000000000000017f1d3a73197d7942695638c4fa9ac0fc3688c4f9774b905a14e3a3f171bac586c55e83ff97a1aeffb3af00adb22c6bb0000000000000000000000000000000008b3f481e3aaa0f1a09e30ed741d8ae4fcf5e095d5d00af600db18cb2c04b3edd03cc744a2888ae40caa232946c5e7e1";

    AnchorCodecHarness internal codec = new AnchorCodecHarness();
    NiuMetaBatchAtmLens internal lens = new NiuMetaBatchAtmLens();
    NiuMetaPauseAuthority internal auth;
    NiuMetaGovernanceExecutor internal ge;
    NiuMetaBatchAtm internal atm;
    NiuMetaL1Vault internal vault;
    NiuMetaBatchAtm.Endpoint internal end0;
    NiuMetaBatchAtm.AnchorState internal st0;
    string internal fx;
    bool internal real;

    function setUp() public {
        (bool pok, bytes memory pr) = address(0x0b).staticcall(abi.encodePacked(G1, G1));
        real = pok && pr.length == 128;
        // L-3 (audit 2026-11-11): the Prague / release-gate run must have the real precompiles
        require(real || !vm.envOr("NIUMETA_REQUIRE_EIP2537", false), "EIP-2537 required: run with --evm-version prague");
        if (!real) return;
        vm.chainId(1);
        vm.warp(1_800_000_000);
        fx = vm.readFile("test/Ethereum/fixtures/g10/g10_fixture.json");
        auth = new NiuMetaPauseAuthority();
        NiuMetaGovernanceAuthority gauth = new NiuMetaGovernanceAuthority();
        BatchAtmMockSP1 sp1 = new BatchAtmMockSP1();
        BatchAtmMockRiscZero r0 = new BatchAtmMockRiscZero();
        L1VaultMockFiatToken usdc = new L1VaultMockFiatToken();
        uint16[] memory shards = new uint16[](1);
        NiuMetaBatchAtm.Endpoint[] memory es = new NiuMetaBatchAtm.Endpoint[](1);
        end0 = NiuMetaBatchAtm.Endpoint({
            epoch: 1,
            committeeRoot: vm.parseJsonBytes32(fx, ".committeeRoot"),
            pkRoot: vm.parseJsonBytes32(fx, ".pkRoot"),
            startHeight: 1000,
            startTime: uint64(vm.getBlockTimestamp())
        });
        es[0] = end0;
        uint64 n = vm.getNonce(address(this));
        address predictedVault = vm.computeCreateAddress(address(this), n + 2);
        ge = new NiuMetaGovernanceExecutor(predictedVault, address(gauth));
        atm = new NiuMetaBatchAtm(_params(predictedVault, address(sp1), address(r0)), shards, es);
        vault = new NiuMetaL1Vault(address(usdc), address(ge), address(auth), address(atm), NiuMetaL1Vault.BudgetParams(1e27, 0, 1e27), MIN_DEPOSIT_USDC6);
        assertEq(address(vault), predictedVault);
        NiuMetaBatchAtm.AnchorView memory v;
        v.effCommit = lens.anchorCommitOf(atm, 0, end0);
        v.effEpoch = 1;
        v.effTime = uint64(vm.getBlockTimestamp());
        st0 = codec.packAnchor(v);
        assertEq(keccak256(abi.encode(st0)), atm.anchorHash(0));
    }

    function _params(address v, address sp1, address r0) internal view returns (NiuMetaBatchAtm.Params memory p) {
        p.sp1Verifier = sp1;
        p.batchProgramVKey = keccak256("bv");
        p.keepAliveProgramVKey = keccak256("kv");
        p.riscZeroVerifier = r0;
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

    function _act(uint64 seq, uint8 kind, bytes32 arg, uint64 nonce, uint64 prevValidUntil)
        internal
        view
        returns (NiuMetaGovernanceExecutor.Action memory)
    {
        return NiuMetaGovernanceExecutor.Action({
            shard: 0,
            seq: seq,
            kind: kind,
            target: address(vault),
            arg: arg,
            nonce: nonce,
            codeHash: bytes32(0),
            configHash: bytes32(0),
            prevValidUntil: prevValidUntil,
            validUntil: uint64(1_800_000_000 + 7 days)
        });
    }

    /// Rust queue calldata: byte-identical with forge's own ABI encoding, and accepted by the real contracts.
    function test_rust_calldata_end_to_end() public {
        if (!real) {
            vm.skip(true); // L-3: reported as skipped, never a silent pass
            return;
        }
        bytes memory cd1 = vm.parseJsonBytes(fx, ".queuePause");
        bytes memory cd2 = vm.parseJsonBytes(fx, ".queueUnpause");
        bytes memory ex2 = vm.parseJsonBytes(fx, ".executeUnpause");
        NiuMetaGovernanceExecutor.Action memory a1 = _act(1, 1, bytes32(0), 0, 0);
        NiuMetaGovernanceExecutor.Action memory a2 = _act(2, 2, bytes32(type(uint256).max), uint64(vault.stopNonce() + 1), uint64(1_800_000_000 + 7 days));
        // byte identity: rebuild the outer call from the Rust CoSign bytes
        (, bytes memory cos1) = abi.decode(_args(cd1), (NiuMetaGovernanceExecutor.Action, bytes));
        assertEq(cd1, abi.encodeCall(ge.queue, (a1, cos1)), "queue calldata (outer) byte-identical");
        NiuMetaPauseAuthority.CoSign memory c = abi.decode(cos1, (NiuMetaPauseAuthority.CoSign));
        assertEq(cos1, abi.encode(c), "CoSign encoding byte-identical");
        assertEq(c.end.pkRoot, end0.pkRoot);
        assertEq(keccak256(abi.encode(c.st)), atm.anchorHash(0));
        assertEq(ex2, abi.encodeCall(ge.execute, (a2)), "execute calldata byte-identical");
        // real EIP-2537 acceptance
        (bool ok, bytes memory ret) = address(ge).call(cd1);
        assertTrue(ok, "queue(PAUSE) with Rust calldata");
        assertEq(abi.decode(ret, (bytes32)), ge.actionHash(a1));
        assertTrue(vault.paused());
        emit log_named_uint("stopNonce after pause", vault.stopNonce());
        (ok,) = address(ge).call(cd2);
        assertTrue(ok, "queue(UNPAUSE) with Rust calldata");
        (ok,) = address(ge).call(ex2);
        assertFalse(ok, "execute before timelock");
        vm.warp(block.timestamp + 3 days);
        (ok,) = address(ge).call(ex2);
        assertTrue(ok, "execute after 3 d (permissionless)");
        assertFalse(vault.paused());
    }

    function _args(bytes memory cd) internal pure returns (bytes memory r) {
        r = new bytes(cd.length - 4);
        for (uint256 i = 0; i < r.length; i++) {
            r[i] = cd[i + 4];
        }
    }
}
