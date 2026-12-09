// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;
import {MIN_DEPOSIT_USDC6} from "./L1VaultMocks.sol";

import {NiuMetaBatchAtmPv} from "../../src/Ethereum/NiuMetaBatchAtmPv.sol";

import {NiuMetaL1Vault} from "../../src/Ethereum/NiuMetaL1Vault.sol";
import {IL1VaultPayout} from "../../src/Ethereum/IL1VaultPayout.sol";
import {L1VaultBase} from "./L1VaultBase.sol";
import {L1VaultMockAtm, L1VaultMockVerifier} from "./L1VaultMocks.sol";

interface IGovView {
    function governance() external view returns (address);
}

/// @notice Fully configurable C-11 atm stand-in.
contract L1VaultMockAtmCfg {
    address public vault;
    address public guardAuthority;
    address public sp1Verifier;
    address public riscZeroVerifier;
    bytes32 public batchProgramVKey = keccak256("b");
    bytes32 public keepAliveProgramVKey = keccak256("k");
    bytes32 public batchImageId = keccak256("bi");
    bytes32 public keepAliveImageId = keccak256("ki");
    bytes32 public genesisAnchorsDigest = keccak256("g");
    /// @dev code-size split: real stateless decoder (vault scans + pins it)
    address public immutable pvCodec = address(new NiuMetaBatchAtmPv(1, 1, 1, 1));
    address public govOverride;

    function setGov(address g) external {
        govOverride = g;
    }

    function setGenesisDigest(bytes32 d) external {
        genesisAnchorsDigest = d;
    }

    function governance() external view returns (address) {
        return govOverride != address(0) ? govOverride : IGovView(vault).governance();
    }

    constructor(address v, address g, address s, address r) {
        vault = v;
        guardAuthority = g;
        sp1Verifier = s;
        riscZeroVerifier = r;
    }

    function setIds(bytes32 bv, bytes32 kv, bytes32 bi, bytes32 ki) external {
        batchProgramVKey = bv;
        keepAliveProgramVKey = kv;
        batchImageId = bi;
        keepAliveImageId = ki;
    }

    function pay(address to, uint256 amount) external {
        IL1VaultPayout(vault).payout(keccak256(abi.encode(to, amount)), to, amount, address(0), 0, 0, type(uint256).max);
    }
}

/// @notice Same config surface, plus a reachable DELEGATECALL (a proxy-like atm) — must be refused.
contract L1VaultMockAtmDelegating is L1VaultMockAtmCfg {
    constructor(address v, address g, address s, address r) L1VaultMockAtmCfg(v, g, s, r) {}

    function exec(address target, bytes calldata data) external returns (bool ok) {
        (ok,) = target.delegatecall(data);
    }
}

/// @notice A "verifier" whose code contains a reachable DELEGATECALL (e.g. an upgradeable router).
contract L1VaultMockRouterVerifier {
    address public impl;

    fallback() external {
        (bool ok,) = impl.delegatecall(msg.data);
        require(ok);
    }
}

/// @notice P1 contract ruling list (2026-11-09) items implemented in the vault: C-3, C-11, initial
///         atm at construction, `outstanding` / `withdrawalPaid` views, privilege surface.
contract L1VaultC1Test is L1VaultBase {
    function _cfg() internal returns (L1VaultMockAtmCfg) {
        return new L1VaultMockAtmCfg(
            address(vault), address(auth), address(new L1VaultMockVerifier(1)), address(new L1VaultMockVerifier(2))
        );
    }

    function test_c11_proposeChecksConfig() public {
        L1VaultMockAtmCfg ok = _cfg();
        vm.prank(address(gov));
        vault.proposeAtm(address(ok));
        assertEq(vault.pendingAtmConfigHash(), vault.atmConfigHash(address(ok)));

        address v1 = address(new L1VaultMockVerifier(1));
        address v2 = address(new L1VaultMockVerifier(2));
        // wrong vault
        L1VaultMockAtmCfg bad = new L1VaultMockAtmCfg(address(0x1234), address(auth), v1, v2);
        vm.prank(address(gov));
        vm.expectRevert(NiuMetaL1Vault.L1V_AtmConfigMismatch.selector);
        vault.proposeAtm(address(bad));
        // wrong guard authority (pause authority must be shared)
        bad = new L1VaultMockAtmCfg(address(vault), address(0x5678), v1, v2);
        vm.prank(address(gov));
        vm.expectRevert(NiuMetaL1Vault.L1V_AtmConfigMismatch.selector);
        vault.proposeAtm(address(bad));
        // same verifier twice / verifier without code
        bad = new L1VaultMockAtmCfg(address(vault), address(auth), v1, v1);
        vm.prank(address(gov));
        vm.expectRevert(NiuMetaL1Vault.L1V_AtmConfigMismatch.selector);
        vault.proposeAtm(address(bad));
        bad = new L1VaultMockAtmCfg(address(vault), address(auth), v1, address(0xbeef));
        vm.prank(address(gov));
        vm.expectRevert(NiuMetaL1Vault.L1V_AtmConfigMismatch.selector);
        vault.proposeAtm(address(bad));
        // zero / equal vkeys or image ids
        bad = new L1VaultMockAtmCfg(address(vault), address(auth), v1, v2);
        bad.setIds(keccak256("b"), keccak256("b"), keccak256("bi"), keccak256("ki"));
        vm.prank(address(gov));
        vm.expectRevert(NiuMetaL1Vault.L1V_AtmConfigMismatch.selector);
        vault.proposeAtm(address(bad));
        bad.setIds(keccak256("b"), keccak256("k"), bytes32(0), keccak256("ki"));
        vm.prank(address(gov));
        vm.expectRevert(NiuMetaL1Vault.L1V_AtmConfigMismatch.selector);
        vault.proposeAtm(address(bad));
    }

    function test_c11_noDelegatecallAnywhere() public {
        address v1 = address(new L1VaultMockVerifier(1));
        address v2 = address(new L1VaultMockVerifier(2));
        L1VaultMockAtmDelegating proxyLike = new L1VaultMockAtmDelegating(address(vault), address(auth), v1, v2);
        vm.prank(address(gov));
        vm.expectRevert(NiuMetaL1Vault.L1V_ForbiddenOpcode.selector);
        vault.proposeAtm(address(proxyLike));
        // a verifier that delegates (router / proxy) is refused as well
        address router = address(new L1VaultMockRouterVerifier());
        L1VaultMockAtmCfg viaRouter = new L1VaultMockAtmCfg(address(vault), address(auth), v1, router);
        vm.prank(address(gov));
        vm.expectRevert(NiuMetaL1Vault.L1V_ForbiddenOpcode.selector);
        vault.proposeAtm(address(viaRouter));
        // the vendored real SP1 verifiers pass the scan
        address plonk = _create("test/Ethereum/mocks/BatchAtmSP1VerifierPlonk_v6.1.0.creation.hex");
        address groth = _create("test/Ethereum/mocks/BatchAtmSP1VerifierGroth16_v6.1.0.creation.hex");
        L1VaultMockAtmCfg real = new L1VaultMockAtmCfg(address(vault), address(auth), plonk, groth);
        // N-M3: they are stateless direct verifiers (no SLOAD / SSTORE / CREATE* / DELEGATECALL /
        // CALLCODE / SELFDESTRUCT reachable) ⇒ installable
        vm.prank(address(gov));
        vault.proposeAtm(address(real));
        // the older vendored release (v6.0.0) passes as well: a fresh-version direct verifier is fine
        address plonk0 = _create("test/Ethereum/mocks/BatchAtmSP1VerifierPlonk_v6.0.0.creation.hex");
        address groth0 = _create("test/Ethereum/mocks/BatchAtmSP1VerifierGroth16_v6.0.0.creation.hex");
        L1VaultMockAtmCfg old = new L1VaultMockAtmCfg(address(vault), address(auth), plonk0, groth0);
        vault.atmConfigHash(address(old));
    }

    /// @dev N-M3 with the real RISC Zero verifier: the immutable `RiscZeroGroth16Verifier` of
    ///      risc0-ethereum v3.1.0 (ControlID for zkVM 3.1.0, vendor/risc0-ethereum-v3.1.0) passes the
    ///      structural check paired with the real SP1 PLONK verifier; the upgradeable
    ///      `RiscZeroVerifierRouter` (owner-set routes in storage) fails it.
    function test_nm3_realRiscZeroGroth16_passes_routerFails() public {
        address r0 = _create("test/Ethereum/mocks/RiscZeroGroth16Verifier_v3.1.0.creation.hex");
        address router = _create("test/Ethereum/mocks/RiscZeroVerifierRouter_v3.1.0.creation.hex");
        address plonk = _create("test/Ethereum/mocks/BatchAtmSP1VerifierPlonk_v6.1.0.creation.hex");
        // the deployed verifier carries the 3.1.0 (GHSA-g6qg-9j8p-7j87 fixed) control root / BN254 control id
        (bool ok, bytes memory ret) = r0.staticcall(abi.encodeWithSignature("BN254_CONTROL_ID()"));
        assertTrue(ok);
        assertEq(abi.decode(ret, (bytes32)), hex"0ac2eaf9d5ae64ffb75c4747fde32456e9ee6db3b32350cb2a0614ba91d081de");
        (ok, ret) = r0.staticcall(abi.encodeWithSignature("CONTROL_ROOT_0()"));
        assertTrue(ok);
        assertTrue(abi.decode(ret, (bytes16)) != bytes16(0), "control root set");
        // I-F5-1: the final vendored bytecodes run through the full C-11 config check
        address groth = _create("test/Ethereum/mocks/BatchAtmSP1VerifierGroth16_v6.1.0.creation.hex");
        vault.atmConfigHash(address(new L1VaultMockAtmCfg(address(vault), address(auth), groth, r0)));
        L1VaultMockAtmCfg good = new L1VaultMockAtmCfg(address(vault), address(auth), plonk, r0);
        vault.atmConfigHash(address(good));
        vm.prank(address(gov));
        vault.proposeAtm(address(good));
        L1VaultMockAtmCfg bad = new L1VaultMockAtmCfg(address(vault), address(auth), plonk, router);
        vm.prank(address(gov));
        vm.expectRevert(NiuMetaL1Vault.L1V_VerifierNotStateless.selector);
        vault.proposeAtm(address(bad));
    }

    // ── item 6 (user ruling 2026-11-10 #6): atm points DIRECTLY at the official bare verifiers ─────
    // Runtime code fetched read-only (eth_getCode, 2026-11-10) from Ethereum mainnet into
    // test/Ethereum/mocks/mainnet/ and pinned by gate G-ZK-VERIFIER-VENDOR-PIN (sha256 + keccak).
    address internal constant R0_BARE = 0x8c915b5071206C6E328BC18529586c513408aB3b;
    address internal constant SP1_PLONK_BARE = 0xc3c6dDDAc8829b233Dc6536Ec024775a57b0AF2A;
    address internal constant SP1_GROTH_BARE = 0xb69f2584CBcFf99a58C4e7002E8b89Af54a6f4e2;
    address internal constant R0_ROUTER = 0x8EaB2D97Dfce405A1692a21b3ff3A172d593D319;
    address internal constant R0_ESTOP = 0x5144A37e65fd032F628663Cb21E16490378a8630;
    address internal constant SP1_GW_PLONK = 0x3B6041173B80E77f038f3F2C0f9744f04837185e;
    address internal constant SP1_GW_GROTH = 0x397A5f7f3dBd538f23DE225B51f532c34448dA9B;

    function _etchMainnet(address at, string memory file, bytes32 wantKeccak) internal returns (address) {
        vm.etch(at, vm.parseBytes(vm.readFile(string.concat("test/Ethereum/mocks/mainnet/", file))));
        assertEq(at.codehash, wantKeccak, file);
        return at;
    }

    /// @dev The exact mainnet runtime of the three bare verifiers passes the N-M3 structural check at
    ///      their official addresses (paired as deployed: SP1 PLONK + RISC Zero Groth16; Groth16 too);
    ///      every owner-controlled wrapper of them — RISC Zero router (3-day timelock owner),
    ///      RISC Zero EmergencyStop (EOA owner, `estop()`), SP1 PLONK / Groth16 gateways (2/3 Safe,
    ///      `freezeRoute`) — is refused, in either verifier slot.
    function test_nm3_officialMainnetBareVerifiers_pass_wrappersFail() public {
        address r0 = _etchMainnet(
            R0_BARE, "RiscZeroGroth16Verifier_0x8c915b50.runtime.hex",
            0x8639f10cacfaa87a9e4f18db3a357ae496a9c835e74ab43ac0c63143226bc59a
        );
        address plonk = _etchMainnet(
            SP1_PLONK_BARE, "SP1VerifierPlonk_v6.1.0_0xc3c6dDDA.runtime.hex",
            0xa5c9448eec43538d11533b207300fd13277c14c0800d33549a9492e7e8bdf84b
        );
        address groth = _etchMainnet(
            SP1_GROTH_BARE, "SP1VerifierGroth16_v6.1.0_0xb69f2584.runtime.hex",
            0xcceb864cd8a5a36b2073a8f2b32a773835cd2dd2c78a56f8e6fdb942feff04dd
        );
        address[4] memory wrappers = [
            _etchMainnet(
                R0_ROUTER, "RiscZeroVerifierRouter_0x8EaB2D97.runtime.hex",
                0x063e95c836fe8ba9cf81b200e67b069864dc85d0dfc694179cf148ecb7b742d6
            ),
            _etchMainnet(
                R0_ESTOP, "RiscZeroVerifierEmergencyStop_0x5144A37e.runtime.hex",
                0x79f5fa006e3ce08e49984495ffd9dc4d17379e5118696c8ac13b94545b3f1e21
            ),
            _etchMainnet(
                SP1_GW_PLONK, "SP1VerifierGatewayPlonk_0x3B604117.runtime.hex",
                0xdcba737cf430260fdbc8010a56d97a9f29e64465155819e74d75da8f95eb24ed
            ),
            _etchMainnet(
                SP1_GW_GROTH, "SP1VerifierGatewayGroth16_0x397A5f7f.runtime.hex",
                0x11612dc6695484a4dfcac5ae1a7bcb093f891eb93d8aa9ddeca7f24a1f3b7d57
            )
        ];
        // bare: installable
        vault.atmConfigHash(address(new L1VaultMockAtmCfg(address(vault), address(auth), groth, r0)));
        L1VaultMockAtmCfg good = new L1VaultMockAtmCfg(address(vault), address(auth), plonk, r0);
        vm.prank(address(gov));
        vault.proposeAtm(address(good));
        // wrappers: refused in either slot (each reads owner-set routes / paused flag from storage)
        for (uint256 i = 0; i < wrappers.length; i++) {
            L1VaultMockAtmCfg asR0 = new L1VaultMockAtmCfg(address(vault), address(auth), plonk, wrappers[i]);
            L1VaultMockAtmCfg asSp1 = new L1VaultMockAtmCfg(address(vault), address(auth), wrappers[i], r0);
            vm.expectRevert(NiuMetaL1Vault.L1V_VerifierNotStateless.selector);
            vault.atmConfigHash(address(asR0));
            vm.expectRevert(NiuMetaL1Vault.L1V_VerifierNotStateless.selector);
            vault.atmConfigHash(address(asSp1));
            vm.prank(address(gov));
            vm.expectRevert(NiuMetaL1Vault.L1V_VerifierNotStateless.selector);
            vault.proposeAtm(address(asR0));
        }
    }

    function test_c11_configPinned_verifierCodeChange_rejected() public {
        L1VaultMockAtmCfg a = _cfg();
        vm.prank(address(gov));
        vault.proposeAtm(address(a));
        vm.etch(a.riscZeroVerifier(), address(new L1VaultMockVerifier(99)).code);
        vm.warp(block.timestamp + 3 days);
        vm.expectRevert(NiuMetaL1Vault.L1V_CodehashChanged.selector);
        vault.executeAtm();
    }

    function test_initialAtm_atConstruction() public {
        address predicted = vm.computeCreateAddress(address(this), vm.getNonce(address(this)) + 3);
        // atm (and its two verifiers) deployed first against the predicted vault address
        L1VaultMockAtmCfg a = new L1VaultMockAtmCfg(
            predicted, address(auth), address(new L1VaultMockVerifier(1)), address(new L1VaultMockVerifier(2))
        );
        a.setGov(address(gov));
        NiuMetaL1Vault v = new NiuMetaL1Vault(address(usdc), address(gov), address(auth), address(a), NiuMetaL1Vault.BudgetParams(1e27, 0, 1e27), MIN_DEPOSIT_USDC6);
        assertEq(address(v), predicted);
        assertEq(v.atm(), address(a), "installed without any governance action");
        vm.prank(user);
        usdc.approve(address(v), type(uint256).max);
        vm.prank(user);
        v.deposit(MIN_DEPOSIT_USDC6, PRINCIPAL);
        a.pay(address(7), 3e6);
        assertEq(usdc.balanceOf(address(7)), 3e6);
        assertEq(v.outstanding(), MIN_DEPOSIT_USDC6 - 3e6);
        assertTrue(v.withdrawalPaid(keccak256(abi.encode(address(7), uint256(3e6)))));
        // a mis-wired initial atm is refused
        L1VaultMockAtm wrong = new L1VaultMockAtm(IL1VaultPayout(address(0x99)));
        vm.expectRevert(NiuMetaL1Vault.L1V_AtmConfigMismatch.selector);
        new NiuMetaL1Vault(address(usdc), address(gov), address(auth), address(wrong), NiuMetaL1Vault.BudgetParams(1e27, 0, 1e27), MIN_DEPOSIT_USDC6);
    }

    /// @dev C-3: unpause never checks `balanceOf ≥ totalDeposited − totalPaidOut`.
    function test_c3_unpause_ignoresBalanceShortfall() public {
        vm.prank(user);
        vault.deposit(100e6, PRINCIPAL);
        vm.prank(address(gov));
        vault.pause();
        deal(address(usdc), address(vault), 1e6); // e.g. an issuer seizure
        assertLt(usdc.balanceOf(address(vault)), vault.outstanding());
        vm.prank(address(gov));
        vault.unpause();
        assertFalse(vault.paused());
    }

    /// @dev Privilege surface (2026-11-09 audit): governance-only selectors are exactly
    ///      pause / unpause / proposeAtm; everything else is permissionless or atm-only; the
    ///      deployer (this test contract) holds nothing.
    function test_privilegeSurface() public {
        vm.expectRevert(NiuMetaL1Vault.L1V_NotGovernance.selector);
        vault.pause();
        vm.expectRevert(NiuMetaL1Vault.L1V_NotGovernance.selector);
        vault.unpause();
        vm.expectRevert(NiuMetaL1Vault.L1V_NotGovernance.selector);
        vault.proposeAtm(address(atm));
        string[4] memory gone = ["cancelAtm()", "setAtm(address)", "rescue(address,uint256)", "upgradeTo(address)"];
        for (uint256 i = 0; i < gone.length; i++) {
            (bool ok,) = address(vault).call(abi.encodeWithSignature(gone[i], address(1), uint256(1)));
            assertFalse(ok, gone[i]);
        }
    }

    function _create(string memory path) internal returns (address a) {
        bytes memory code = vm.parseBytes(vm.readFile(path));
        assembly ("memory-safe") {
            a := create(0, add(code, 0x20), mload(code))
        }
        require(a != address(0), "deploy");
    }
}
