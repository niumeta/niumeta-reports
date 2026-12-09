// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {Script} from "forge-std/Script.sol";
import {NiuMetaPauseAuthority} from "../src/Ethereum/NiuMetaPauseAuthority.sol";
import {NiuMetaGovernanceAuthority} from "../src/Ethereum/NiuMetaGovernanceAuthority.sol";
import {NiuMetaGovernanceExecutor} from "../src/Ethereum/NiuMetaGovernanceExecutor.sol";
import {NiuMetaBatchAtm, NiuMetaAnchorCodec} from "../src/Ethereum/NiuMetaBatchAtm.sol";
import {NiuMetaBatchAtmPv} from "../src/Ethereum/NiuMetaBatchAtmPv.sol";
import {NiuMetaL1Vault} from "../src/Ethereum/NiuMetaL1Vault.sol";
import {EthL1GenesisCommittee} from "./EthL1GenesisCommittee.sol";

/// @title DeployEthL1 — Ethereum-mainnet deployment of the NiuMeta bridge contracts (C-8 parameters)
///
/// @notice Deploys, from ONE broadcaster EOA in five consecutive CREATEs (addresses predicted from its nonce):
///           1. NiuMetaPauseAuthority          (no arguments)
///           2. NiuMetaGovernanceAuthority     (no arguments)
///           3. NiuMetaGovernanceExecutor      (vault = predicted #5, authority = #2)
///           4. NiuMetaBatchAtm                (C-8 P-1..P-15, vault = predicted #5, guard = #1, governance = #3;
///                                              creates NiuMetaBatchAtmPv)
///           5. NiuMetaL1Vault                 (USDC, governance = #3, pause authority = #1, initialAtm = #4,
///                                              BudgetParams = C-8 P-16, minDeposit = C-8 P-11)
///         then re-reads everything (`check`). Parameter SSoT: `docs/交接班/节点/bridge-eth-p1/P1-C8-构造参数表.md`
///         and `contracts/audit/README.md` §7. No owner, no setter: nothing here can be fixed after deployment
///         except through D-19 (new atm) — read the output before funding anything.
///
/// @dev Inputs from the environment (Phase 0: genesis shard 0 only; values come from the NiuMeta production
///      genesis / committed committee, never from local configuration of a node):
///        NIUMETA_NETWORK_ID            bytes32  keccak256("NiuMeta" ‖ genesis_hash)
///        NIUMETA_GENESIS_EPOCH         uint     committee epoch of the genesis endpoint
///        NIUMETA_GENESIS_COMMITTEE_ROOT bytes32 BLAKE3 over the 129 canonical compressed keys
///        NIUMETA_GENESIS_PK_ROOT       bytes32  keccak Merkle root (width 256) over the EIP-2537 keys
///        NIUMETA_GENESIS_START_HEIGHT  uint
///        NIUMETA_GENESIS_START_TIME    uint     unix seconds, ≤ deployment time and ≥ deployment time − 2 h
///        NIUMETA_GENESIS_COMMITTEE     path     JSON {"keys": [129 × 0x‖128-byte EIP-2537 G1 key],
///                                               "principals": [129 × bytes32], "pops": [129 × 0x‖256-byte
///                                               EIP-2537 G2 PoP signature]} of the genesis committee, keys in
///                                               canonical (ascending compressed) order — from NiuMeta committed
///                                               state (the committee's registered keys, principals and PoPs)
///      Optional: NIUMETA_DEPLOY_OUT (JSON record path, default `broadcast/DeployEthL1.s.sol/<chainid>/deployment.json`).
///
///      Pre-flight (refuses to broadcast otherwise): chain id 1; EIP-2537 present (G1ADD at 0x0b answers);
///      the two verifier addresses hold exactly the pinned bare runtimes (`params/zk/zk-stack-pins.toml`) and are
///      not EIP-7702 designators; USDC has code; audit M-1: the genesis committee file recomputes BOTH
///      `committeeRoot` (BLAKE3) and `pkRoot` (keccak tree) of the genesis endpoint and every key's PoP verifies
///      (`checkGenesisCommittee`); the genesis endpoint is fresh (`checkGenesisFresh`: start time within the last
///      2 h, i.e. the current ~100-min NiuMeta committee epoch plus deployment slack, so the genesis anchor starts
///      with almost its whole age budget — the atm measures its age from the start time, see its constructor).
///
///      Post-deploy `check`: wiring; every C-8 value read back; `maxAnchorAge`, `policyDigest`,
///      `genesisAnchorsDigest`, `anchorHash(0)` recomputed; the vault's structural scan re-run
///      (`atmConfigHash(atm)`) and its config hash recomputed from the observed code hashes; each deployed
///      runtime equal to this build's runtime with immutable slots masked (artifact `immutableReferences`),
///      immutables themselves covered by the read-back.
///
///      Use: `forge script script/DeployEthL1.s.sol --rpc-url <rpc> --broadcast --sender <eoa> <wallet flags>`.
///      Re-verify an existing deployment: `forge script script/DeployEthL1.s.sol --sig 'verify(address)' <vault>
///      --rpc-url <rpc>` (needs the same environment). Dry run on a local Prague anvil: see audit README §7.
contract DeployEthL1 is Script {
    // ── C-8 (all immutable after deployment) ────────────────────────────────
    uint256 internal constant CHAIN_ID = 1;
    address internal constant USDC = 0xA0b86991c6218b36c1d19D4a2e9Eb0cE3606eB48;
    /// P-12 / P-13: official bare verifiers (no owner, no storage, no stop switch)
    address internal constant SP1_VERIFIER = 0xc3c6dDDAc8829b233Dc6536Ec024775a57b0AF2A;
    address internal constant R0_VERIFIER = 0x8c915b5071206C6E328BC18529586c513408aB3b;
    /// runtime keccak pinned in `params/zk/zk-stack-pins.toml` (release gate G-ZK-VERIFIER-VENDOR-PIN)
    bytes32 internal constant SP1_VERIFIER_RUNTIME_KECCAK =
        0xa5c9448eec43538d11533b207300fd13277c14c0800d33549a9492e7e8bdf84b;
    bytes32 internal constant R0_VERIFIER_RUNTIME_KECCAK =
        0x8639f10cacfaa87a9e4f18db3a357ae496a9c835e74ab43ac0c63143226bc59a;
    /// risc0-ethereum 3.1.0 verifier (GHSA-mm6c-35cm-g4x2 / GHSA-g6qg-9j8p-7j87 fix): readable cross-check of what the
    /// runtime keccak already pins. The pre-fix selectors 0x73c457ba (3.0.0) / 0xbb001d44 (2.2.0) must never appear.
    bytes4 internal constant R0_SELECTOR = 0xe71e6620;
    /// program identities (P3-C §3.3 reproducible-build candidates; rebuild if guests / toolchains change)
    bytes32 internal constant BATCH_VKEY = 0x0081f11fbb1d89614ef2fec4f47eb9c02702764564f34a5a1af6772027ac94c2;
    bytes32 internal constant KEEPALIVE_VKEY = 0x000763b2adc188177fdc3689b295b42f7e1fa7880196917ab7f73ea05d879f52;
    bytes32 internal constant BATCH_IMAGE_ID = 0xeeadbc5b0e50368ef194849b495f0cfec79810d3ef175184db0dd3248151fb2e;
    bytes32 internal constant KEEPALIVE_IMAGE_ID = 0x2ae285a4c698dd29196c7924730f12cbde02933863aaab74a10b6e7c493785c3;

    uint256 internal constant USDC6 = 1e6;
    uint256 internal constant P1_CLAIM_DELAY = 1 hours;
    uint256 internal constant P2_LARGE_THRESHOLD = 10_000 * USDC6;
    uint256 internal constant P3_LARGE_CLAIM_DELAY = 24 hours;
    uint256 internal constant P4_DAILY_INITIAL = 100_000 * USDC6;
    uint256 internal constant P4_DAILY_STEP = 5_000 * USDC6;
    uint256 internal constant P4_DAILY_FINAL = 1_000_000 * USDC6;
    uint256 internal constant P5_HOURLY_INITIAL = 20_000 * USDC6;
    uint256 internal constant P5_HOURLY_STEP = 1_000 * USDC6;
    uint256 internal constant P5_HOURLY_FINAL = 200_000 * USDC6;
    uint256 internal constant P6_TVL_BPS = 1_250;
    uint256 internal constant P7_MIN_WITHDRAWAL = 10 * USDC6;
    uint256 internal constant P8_D13_SLOPE_BPS = 10_000;
    uint256 internal constant P9_MARGIN = 1 days;
    uint256 internal constant P10_PRIORITY_WINDOW = 1 hours;
    uint256 internal constant P11_MIN_DEPOSIT = 50_000_000; // C-8 P-11: 50 USDC (owner ruling 2026-11-24)
    uint256 internal constant P15_ANCHOR_DELAY = 6 hours;
    /// derived: 14 d unbonding − P-9 − P-15
    uint256 internal constant MAX_ANCHOR_AGE = 12 days + 18 hours;
    /// M-1: genesis endpoint freshness at deployment (one ~100-min NiuMeta committee epoch + 20 min slack)
    uint256 internal constant GENESIS_MAX_AGE = 2 hours;

    string internal constant GOV_DST = "NIUMETA_ETH_L1_GOV_V1_20261109_BLS_SIG";
    string internal constant PAUSE_DST = "NIUMETA_ETH_L1_PAUSE_V1_20261109_BLS_SIG";
    bytes internal constant G1_GEN =
        hex"0000000000000000000000000000000017f1d3a73197d7942695638c4fa9ac0fc3688c4f9774b905a14e3a3f171bac586c55e83ff97a1aeffb3af00adb22c6bb0000000000000000000000000000000008b3f481e3aaa0f1a09e30ed741d8ae4fcf5e095d5d00af600db18cb2c04b3edd03cc744a2888ae40caa232946c5e7e1";

    struct Genesis {
        bytes32 networkId;
        NiuMetaBatchAtm.Endpoint end;
    }

    /// @dev M-1: the genesis committee behind `Genesis.end` (canonical order).
    struct GenesisCommittee {
        bytes[] keys;
        bytes32[] principals;
        bytes[] pops;
    }

    struct Deployed {
        address pauseAuthority;
        address govAuthority;
        address executor;
        address atm;
        address pv;
        address vault;
    }

    /// @dev `immutableReferences` entry (JSON keys in alphabetical order for abi.decode).
    struct ImmRef {
        uint256 length;
        uint256 start;
    }

    // ─────────────────────────────────────────────────────────────────────────
    // entry points
    // ─────────────────────────────────────────────────────────────────────────

    function run() external returns (Deployed memory d) {
        Genesis memory g = genesisFromEnv();
        GenesisCommittee memory c = genesisCommitteeFromEnv();
        preflight();
        checkGenesisFresh(g);
        checkGenesisCommittee(g, c);
        vm.startBroadcast();
        (, address deployer,) = vm.readCallers();
        d = deploy(deployer, g);
        vm.stopBroadcast();
        check(d, g);
        _record(d);
    }

    /// @notice Re-run every post-deployment check against an existing vault (no broadcast).
    function verify(address vault) external returns (Deployed memory d) {
        Genesis memory g = genesisFromEnv();
        preflight();
        checkGenesisCommittee(g, genesisCommitteeFromEnv());
        d = discover(vault);
        check(d, g);
    }

    // ─────────────────────────────────────────────────────────────────────────
    // steps (public so tests can drive them without the environment)
    // ─────────────────────────────────────────────────────────────────────────

    function genesisFromEnv() public view returns (Genesis memory g) {
        g.networkId = vm.envBytes32("NIUMETA_NETWORK_ID");
        g.end = NiuMetaBatchAtm.Endpoint({
            epoch: uint64(vm.envUint("NIUMETA_GENESIS_EPOCH")),
            committeeRoot: vm.envBytes32("NIUMETA_GENESIS_COMMITTEE_ROOT"),
            pkRoot: vm.envBytes32("NIUMETA_GENESIS_PK_ROOT"),
            startHeight: uint64(vm.envUint("NIUMETA_GENESIS_START_HEIGHT")),
            startTime: uint64(vm.envUint("NIUMETA_GENESIS_START_TIME"))
        });
    }

    function genesisCommitteeFromEnv() public view returns (GenesisCommittee memory c) {
        string memory json = vm.readFile(vm.envString("NIUMETA_GENESIS_COMMITTEE"));
        c.keys = vm.parseJsonBytesArray(json, ".keys");
        c.principals = vm.parseJsonBytes32Array(json, ".principals");
        c.pops = vm.parseJsonBytesArray(json, ".pops");
    }

    /// @notice M-1 (audit 2026-11-11): the genesis endpoint's `committeeRoot` and `pkRoot` must both be
    ///         recomputed from the same 129 keys (BLAKE3 over canonical compressed keys / width-256 keccak tree),
    ///         and every key must carry a valid PoP for its principal (no rogue genesis key: the authorities trust
    ///         genesis keys without PoP, so one rogue key could otherwise forge any ≥ 99 governance co-signature).
    ///         Needs EIP-2537 (`--evm-version prague`). Comparing the key set with NiuMeta's committed roster is
    ///         part of producing the input file (operator procedure, audit README §7.3).
    function checkGenesisCommittee(Genesis memory g, GenesisCommittee memory c) public view {
        EthL1GenesisCommittee.check(g.end.committeeRoot, g.end.pkRoot, c.keys, c.principals, c.pops);
    }

    /// @notice M-1: deploy only with the current committee endpoint (start time ≤ now, at most `GENESIS_MAX_AGE`
    ///         old). The atm ages the genesis anchor from its start time; an old endpoint would only shorten the
    ///         new atm's life (K-1), never extend the committee's (constructor rule).
    function checkGenesisFresh(Genesis memory g) public view {
        require(g.end.startTime <= block.timestamp, "genesis: start time in the future");
        require(block.timestamp - g.end.startTime <= GENESIS_MAX_AGE, "genesis: endpoint older than 2 h");
    }

    /// @dev `IRiscZeroSelectable.SELECTOR()` of the pinned bare verifier (0 if the call fails).
    function _r0Selector() internal view returns (bytes4 s) {
        (bool ok, bytes memory r) = R0_VERIFIER.staticcall(abi.encodeWithSignature("SELECTOR()"));
        if (ok && r.length == 32) s = abi.decode(r, (bytes4));
    }

    function preflight() public view {
        require(block.chainid == CHAIN_ID, "DeployEthL1: chain id != 1");
        (bool ok, bytes memory r) = address(0x0b).staticcall(abi.encodePacked(G1_GEN, G1_GEN));
        require(ok && r.length == 128, "DeployEthL1: EIP-2537 (Pectra) precompiles missing");
        require(SP1_VERIFIER.code.length != 0 && R0_VERIFIER.code.length != 0, "DeployEthL1: verifier has no code");
        require(keccak256(SP1_VERIFIER.code) == SP1_VERIFIER_RUNTIME_KECCAK, "DeployEthL1: SP1 verifier runtime pin");
        require(keccak256(R0_VERIFIER.code) == R0_VERIFIER_RUNTIME_KECCAK, "DeployEthL1: RISC Zero verifier runtime pin");
        require(_r0Selector() == R0_SELECTOR, "DeployEthL1: RISC Zero verifier selector != 3.1.0");
        require(USDC.code.length != 0, "DeployEthL1: USDC has no code");
    }

    function params(address vault, address pauseAuthority, address executor, bytes32 networkId)
        public
        pure
        returns (NiuMetaBatchAtm.Params memory p)
    {
        p.sp1Verifier = SP1_VERIFIER;
        p.batchProgramVKey = BATCH_VKEY;
        p.keepAliveProgramVKey = KEEPALIVE_VKEY;
        p.riscZeroVerifier = R0_VERIFIER;
        p.batchImageId = BATCH_IMAGE_ID;
        p.keepAliveImageId = KEEPALIVE_IMAGE_ID;
        p.chainId = CHAIN_ID;
        p.networkId = networkId;
        p.vault = vault;
        p.guardAuthority = pauseAuthority;
        p.governance = executor;
        p.claimDelay = P1_CLAIM_DELAY;
        p.anchorDelay = P15_ANCHOR_DELAY;
        p.largeClaimDelay = P3_LARGE_CLAIM_DELAY;
        p.largeThreshold = P2_LARGE_THRESHOLD;
        p.d13SlopeBps = P8_D13_SLOPE_BPS;
        p.unbondingSafetyMargin = P9_MARGIN;
        p.priorityWindow = P10_PRIORITY_WINDOW;
        p.dailyCapInitial = P4_DAILY_INITIAL;
        p.dailyCapStep = P4_DAILY_STEP;
        p.dailyCapFinal = P4_DAILY_FINAL;
        p.hourlyCapInitial = P5_HOURLY_INITIAL;
        p.hourlyCapStep = P5_HOURLY_STEP;
        p.hourlyCapFinal = P5_HOURLY_FINAL;
        p.minWithdrawal = P7_MIN_WITHDRAWAL;
        p.tvlCapBps = P6_TVL_BPS;
    }

    /// @dev Must be called with `deployer` as the CREATE sender of all five deployments (broadcast or prank).
    function deploy(address deployer, Genesis memory g) public returns (Deployed memory d) {
        uint64 n = vm.getNonce(deployer);
        address predictedVault = vm.computeCreateAddress(deployer, n + 4);
        d.pauseAuthority = address(new NiuMetaPauseAuthority());
        d.govAuthority = address(new NiuMetaGovernanceAuthority());
        d.executor = address(new NiuMetaGovernanceExecutor(predictedVault, d.govAuthority));
        uint16[] memory shards = new uint16[](1);
        NiuMetaBatchAtm.Endpoint[] memory ends = new NiuMetaBatchAtm.Endpoint[](1);
        ends[0] = g.end;
        d.atm = address(
            new NiuMetaBatchAtm(params(predictedVault, d.pauseAuthority, d.executor, g.networkId), shards, ends)
        );
        d.vault = address(
            new NiuMetaL1Vault(
                USDC,
                d.executor,
                d.pauseAuthority,
                d.atm,
                NiuMetaL1Vault.BudgetParams(P4_DAILY_INITIAL, P4_DAILY_STEP, P4_DAILY_FINAL),
                P11_MIN_DEPOSIT
            )
        );
        require(d.vault == predictedVault, "DeployEthL1: vault address prediction (nonce moved?)");
        d.pv = address(NiuMetaBatchAtm(d.atm).pvCodec());
    }

    function discover(address vault) public view returns (Deployed memory d) {
        NiuMetaL1Vault v = NiuMetaL1Vault(vault);
        d.vault = vault;
        d.atm = v.atm();
        d.executor = v.governance();
        d.pauseAuthority = address(v.pauseAuthority());
        d.govAuthority = address(NiuMetaGovernanceExecutor(d.executor).authority());
        d.pv = address(NiuMetaBatchAtm(d.atm).pvCodec());
    }

    function check(Deployed memory d, Genesis memory g) public {
        NiuMetaL1Vault v = NiuMetaL1Vault(d.vault);
        NiuMetaBatchAtm a = NiuMetaBatchAtm(d.atm);
        NiuMetaGovernanceExecutor e = NiuMetaGovernanceExecutor(d.executor);
        NiuMetaBatchAtmPv pv = NiuMetaBatchAtmPv(d.pv);

        // ── wiring (I-G4) ──
        require(address(e.vault()) == d.vault && address(e.authority()) == d.govAuthority, "wiring: executor");
        require(keccak256(NiuMetaGovernanceAuthority(d.govAuthority).dst()) == keccak256(bytes(GOV_DST)), "gov DST");
        require(keccak256(NiuMetaPauseAuthority(d.pauseAuthority).dst()) == keccak256(bytes(PAUSE_DST)), "pause DST");
        require(v.governance() == d.executor && address(v.pauseAuthority()) == d.pauseAuthority, "wiring: vault");
        require(v.atm() == d.atm && address(v.usdc()) == USDC, "wiring: vault atm / usdc");
        require(v.pendingAtm() == address(0) && !v.paused() && v.stopNonce() == 0, "vault: fresh state");
        require(address(a.vault()) == d.vault && a.governance() == d.executor, "wiring: atm");
        require(address(a.guardAuthority()) == d.pauseAuthority, "wiring: atm guard");
        require(d.pv != d.atm && d.pv.code.length != 0, "pv codec");

        // ── C-8 read-back ──
        require(a.chainId() == CHAIN_ID && a.networkId() == g.networkId, "chain / network id");
        require(address(a.sp1Verifier()) == SP1_VERIFIER && address(a.riscZeroVerifier()) == R0_VERIFIER, "verifiers");
        require(a.batchProgramVKey() == BATCH_VKEY && a.keepAliveProgramVKey() == KEEPALIVE_VKEY, "vkeys");
        require(a.batchImageId() == BATCH_IMAGE_ID && a.keepAliveImageId() == KEEPALIVE_IMAGE_ID, "image ids");
        require(a.claimDelay() == P1_CLAIM_DELAY && a.anchorDelay() == P15_ANCHOR_DELAY, "P-1 / P-15");
        require(pv.largeThreshold() == P2_LARGE_THRESHOLD && pv.largeClaimDelay() == P3_LARGE_CLAIM_DELAY, "P-2 / P-3");
        require(
            a.dailyCapInitial() == P4_DAILY_INITIAL && a.dailyCapStep() == P4_DAILY_STEP
                && a.dailyCapFinal() == P4_DAILY_FINAL,
            "P-4"
        );
        require(
            a.hourlyCapInitial() == P5_HOURLY_INITIAL && a.hourlyCapStep() == P5_HOURLY_STEP
                && a.hourlyCapFinal() == P5_HOURLY_FINAL,
            "P-5"
        );
        require(a.tvlCapBps() == P6_TVL_BPS && pv.minWithdrawal() == P7_MIN_WITHDRAWAL, "P-6 / P-7");
        require(a.d13SlopeBps() == P8_D13_SLOPE_BPS && a.unbondingSafetyMargin() == P9_MARGIN, "P-8 / P-9");
        require(a.priorityWindow() == P10_PRIORITY_WINDOW && pv.priorityWindow() == P10_PRIORITY_WINDOW, "P-10");
        require(a.maxAnchorAge() == MAX_ANCHOR_AGE, "maxAnchorAge != 12 d 18 h");
        require(v.minDeposit() == P11_MIN_DEPOSIT, "P-11");
        require(
            v.budgetDailyInitial() == P4_DAILY_INITIAL && v.budgetDailyStep() == P4_DAILY_STEP
                && v.budgetDailyFinal() == P4_DAILY_FINAL,
            "P-16"
        );
        require(v.budgetStart() >= a.deployedAt(), "budget clock starts after the atm");
        require(
            a.policyDigest()
                == keccak256(
                    abi.encode(
                        keccak256("NiuMeta_EthLeafPolicy_v1"),
                        uint64(a.deployedAt()),
                        P7_MIN_WITHDRAWAL,
                        P5_HOURLY_INITIAL,
                        P5_HOURLY_STEP,
                        P5_HOURLY_FINAL,
                        uint64(30 days)
                    )
                ),
            "policyDigest"
        );
        uint16[] memory shards = new uint16[](1);
        NiuMetaBatchAtm.Endpoint[] memory ends = new NiuMetaBatchAtm.Endpoint[](1);
        ends[0] = g.end;
        require(a.genesisAnchorsDigest() == keccak256(abi.encode(shards, ends)), "genesisAnchorsDigest");
        NiuMetaBatchAtm.AnchorView memory av;
        av.effCommit = keccak256(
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
        av.effEpoch = g.end.epoch;
        // M-1: the genesis anchor ages from the committee's start time, clamped to the deployment time
        av.effTime = g.end.startTime < a.deployedAt() ? g.end.startTime : uint64(a.deployedAt());
        require(a.anchorHash(0) == keccak256(abi.encode(NiuMetaAnchorCodec.packAnchor(av))), "anchorHash(0)");

        // ── verifiers: pinned bare runtimes + the vault's own structural scan, re-run ──
        require(keccak256(SP1_VERIFIER.code) == SP1_VERIFIER_RUNTIME_KECCAK, "SP1 runtime pin");
        require(keccak256(R0_VERIFIER.code) == R0_VERIFIER_RUNTIME_KECCAK, "RISC Zero runtime pin");
        require(_r0Selector() == R0_SELECTOR, "RISC Zero selector");
        bytes32 cfg = v.atmConfigHash(d.atm); // reverts unless atm / verifiers / pv pass C-11 + N-M3
        require(
            cfg
                == keccak256(
                    abi.encode(
                        d.atm,
                        d.atm.codehash,
                        SP1_VERIFIER,
                        SP1_VERIFIER.codehash,
                        R0_VERIFIER,
                        R0_VERIFIER.codehash,
                        BATCH_VKEY,
                        KEEPALIVE_VKEY,
                        BATCH_IMAGE_ID,
                        KEEPALIVE_IMAGE_ID,
                        a.genesisAnchorsDigest(),
                        d.pv,
                        d.pv.codehash
                    )
                ),
            "atm config hash"
        );

        // ── runtime code == this build (immutable slots masked; immutables checked above) ──
        _assertRuntime(d.pauseAuthority, "NiuMetaPauseAuthority");
        _assertRuntime(d.govAuthority, "NiuMetaGovernanceAuthority");
        _assertRuntime(d.executor, "NiuMetaGovernanceExecutor");
        _assertRuntime(d.atm, "NiuMetaBatchAtm");
        _assertRuntime(d.pv, "NiuMetaBatchAtmPv");
        _assertRuntime(d.vault, "NiuMetaL1Vault");
    }

    // ─────────────────────────────────────────────────────────────────────────
    // helpers
    // ─────────────────────────────────────────────────────────────────────────

    function _artifact(string memory name) internal view returns (string memory) {
        string memory out = vm.envOr("FOUNDRY_OUT", string("out"));
        return vm.readFile(string.concat(vm.projectRoot(), "/", out, "/", name, ".sol/", name, ".json"));
    }

    function _assertRuntime(address at, string memory name) internal view {
        string memory json = _artifact(name);
        bytes memory built = vm.parseJsonBytes(json, ".deployedBytecode.object");
        bytes memory live = at.code;
        require(live.length == built.length, string.concat("runtime length: ", name));
        string memory refsPath = ".deployedBytecode.immutableReferences";
        if (vm.keyExistsJson(json, refsPath)) {
            string[] memory keys = vm.parseJsonKeys(json, refsPath);
            for (uint256 k = 0; k < keys.length; k++) {
                ImmRef[] memory refs =
                    abi.decode(vm.parseJson(json, string.concat(refsPath, ".", keys[k])), (ImmRef[]));
                for (uint256 i = 0; i < refs.length; i++) {
                    for (uint256 j = 0; j < refs[i].length; j++) {
                        live[refs[i].start + j] = 0;
                        built[refs[i].start + j] = 0;
                    }
                }
            }
        }
        require(keccak256(live) == keccak256(built), string.concat("runtime != build: ", name));
    }

    function _record(Deployed memory d) internal {
        string memory k = "ethL1";
        vm.serializeUint(k, "chainId", block.chainid);
        vm.serializeAddress(k, "pauseAuthority", d.pauseAuthority);
        vm.serializeAddress(k, "govAuthority", d.govAuthority);
        vm.serializeAddress(k, "executor", d.executor);
        vm.serializeAddress(k, "atm", d.atm);
        vm.serializeAddress(k, "pvCodec", d.pv);
        vm.serializeBytes32(k, "atmCodehash", d.atm.codehash);
        vm.serializeBytes32(k, "pvCodehash", d.pv.codehash);
        vm.serializeBytes32(k, "vaultCodehash", d.vault.codehash);
        vm.serializeBytes32(k, "executorCodehash", d.executor.codehash);
        vm.serializeBytes32(k, "atmConfigHash", NiuMetaL1Vault(d.vault).atmConfigHash(d.atm));
        vm.serializeUint(k, "atmDeployedAt", NiuMetaBatchAtm(d.atm).deployedAt());
        string memory json = vm.serializeAddress(k, "vault", d.vault);
        string memory dir = string.concat(vm.projectRoot(), "/broadcast/DeployEthL1.s.sol/", vm.toString(block.chainid));
        vm.createDir(dir, true);
        vm.writeJson(json, vm.envOr("NIUMETA_DEPLOY_OUT", string.concat(dir, "/deployment.json")));
    }
}
