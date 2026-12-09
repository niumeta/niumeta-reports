// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {Test} from "forge-std/Test.sol";
import {DeployEthL1} from "../../script/DeployEthL1.s.sol";
import {NiuMetaBatchAtm} from "../../src/Ethereum/NiuMetaBatchAtm.sol";
import {NiuMetaL1Vault} from "../../src/Ethereum/NiuMetaL1Vault.sol";
import {MockG1Add} from "./PauseAuthority.t.sol";

/// @notice `script/DeployEthL1.s.sol` in-process: the five deployments in the documented order with the C-8
///         parameters against the REAL mainnet bare-verifier runtimes (etched at their addresses), then every
///         post-deployment check. Negative cases: wrapper verifier, wrong chain, missing EIP-2537, wrong genesis.
///         Under cancun the EIP-2537 probe is answered by the authority tests' stand-in; under Prague it is real.
contract DeployEthL1ScriptTest is Test {
    address internal constant SP1 = 0xc3c6dDDAc8829b233Dc6536Ec024775a57b0AF2A;
    address internal constant R0 = 0x8c915b5071206C6E328BC18529586c513408aB3b;
    address internal constant USDC = 0xA0b86991c6218b36c1d19D4a2e9Eb0cE3606eB48;
    bytes internal constant G1 =
        hex"0000000000000000000000000000000017f1d3a73197d7942695638c4fa9ac0fc3688c4f9774b905a14e3a3f171bac586c55e83ff97a1aeffb3af00adb22c6bb0000000000000000000000000000000008b3f481e3aaa0f1a09e30ed741d8ae4fcf5e095d5d00af600db18cb2c04b3edd03cc744a2888ae40caa232946c5e7e1";

    DeployEthL1 internal s;
    bool internal realBls;

    function _fixture(string memory file) internal view returns (bytes memory) {
        return vm.parseBytes(vm.readFile(string.concat("test/Ethereum/mocks/mainnet/", file)));
    }

    function setUp() public {
        vm.chainId(1);
        vm.warp(1_800_000_000);
        (bool ok, bytes memory r) = address(0x0b).staticcall(abi.encodePacked(G1, G1));
        realBls = ok && r.length == 128;
        // L-3 (audit 2026-11-11): the Prague / release-gate run must have the real precompiles
        require(realBls || !vm.envOr("NIUMETA_REQUIRE_EIP2537", false), "EIP-2537 required: run with --evm-version prague");
        if (!realBls) vm.etch(address(0x0b), address(new MockG1Add()).code);
        vm.etch(SP1, _fixture("SP1VerifierPlonk_v6.1.0_0xc3c6dDDA.runtime.hex"));
        vm.etch(R0, _fixture("RiscZeroGroth16Verifier_0x8c915b50.runtime.hex"));
        vm.etch(USDC, hex"fe"); // the vault only requires code (no call at construction)
        s = new DeployEthL1();
    }

    function _genesis() internal view returns (DeployEthL1.Genesis memory g) {
        g.networkId = keccak256(abi.encodePacked("NiuMeta", keccak256("test genesis")));
        g.end = NiuMetaBatchAtm.Endpoint({
            epoch: 7,
            committeeRoot: keccak256("committeeRoot"),
            pkRoot: keccak256("pkRoot"),
            startHeight: 42_000,
            startTime: uint64(vm.getBlockTimestamp() - 1 hours)
        });
    }

    function test_deploy_documentedOrder_c8Params_allChecksPass() public {
        s.preflight();
        DeployEthL1.Genesis memory g = _genesis();
        uint64 n = vm.getNonce(address(s));
        DeployEthL1.Deployed memory d = s.deploy(address(s), g);
        assertEq(d.pauseAuthority, vm.computeCreateAddress(address(s), n));
        assertEq(d.govAuthority, vm.computeCreateAddress(address(s), n + 1));
        assertEq(d.executor, vm.computeCreateAddress(address(s), n + 2));
        assertEq(d.atm, vm.computeCreateAddress(address(s), n + 3));
        assertEq(d.vault, vm.computeCreateAddress(address(s), n + 4));
        assertEq(d.pv, vm.computeCreateAddress(d.atm, 1));
        s.check(d, g);
        // discover() from the vault alone yields the same set (verify(address) path)
        DeployEthL1.Deployed memory e = s.discover(d.vault);
        assertEq(abi.encode(e), abi.encode(d));
        assertEq(NiuMetaBatchAtm(d.atm).maxAnchorAge(), 12 days + 18 hours);
        assertEq(NiuMetaBatchAtm(d.atm).anchorDelay(), 6 hours);
        assertEq(NiuMetaL1Vault(d.vault).budgetDailyInitial(), 100_000e6);
    }

    function test_preflight_rejectsWrapperVerifier() public {
        vm.etch(SP1, _fixture("SP1VerifierGatewayPlonk_0x3B604117.runtime.hex"));
        vm.expectRevert(bytes("DeployEthL1: SP1 verifier runtime pin"));
        s.preflight();
        vm.etch(SP1, _fixture("SP1VerifierPlonk_v6.1.0_0xc3c6dDDA.runtime.hex"));
        vm.etch(R0, _fixture("RiscZeroVerifierRouter_0x8EaB2D97.runtime.hex"));
        vm.expectRevert(bytes("DeployEthL1: RISC Zero verifier runtime pin"));
        s.preflight();
    }

    function test_preflight_rejectsWrongChainAndMissingBls() public {
        vm.chainId(11_155_111);
        vm.expectRevert(bytes("DeployEthL1: chain id != 1"));
        s.preflight();
        vm.chainId(1);
        if (realBls) return; // a real precompile cannot be removed; the cancun run covers the missing case
        vm.etch(address(0x0b), hex"60006000fd"); // revert(0, 0)
        vm.expectRevert(bytes("DeployEthL1: EIP-2537 (Pectra) precompiles missing"));
        s.preflight();
    }

    function test_check_rejectsWrongGenesis() public {
        DeployEthL1.Genesis memory g = _genesis();
        DeployEthL1.Deployed memory d = s.deploy(address(s), g);
        g.end.pkRoot = keccak256("other pkRoot");
        vm.expectRevert(bytes("genesisAnchorsDigest"));
        s.check(d, g);
        g = _genesis();
        g.networkId = keccak256("other network");
        vm.expectRevert(bytes("chain / network id"));
        s.check(d, g);
    }
}
