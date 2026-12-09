// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;
import {MIN_DEPOSIT_USDC6} from "../Ethereum/L1VaultMocks.sol";

import {NiuMetaBatchAtmPv} from "../../src/Ethereum/NiuMetaBatchAtmPv.sol";

// Independent security review PoCs (2026-11-09, T3), turned into regression tests (fix batch 4).
// Needs EIP-7702 (Prague):
// forge test --match-path 'test/review/ReviewC11Prague.t.sol' --evm-version prague \
//   --out out-review-prague --cache-path cache-review-prague

import {NiuMetaL1Vault} from "../../src/Ethereum/NiuMetaL1Vault.sol";
import {NiuMetaBatchAtm} from "../../src/Ethereum/NiuMetaBatchAtm.sol";
import {L1VaultBase} from "../Ethereum/L1VaultBase.sol";
import {L1VaultMockVerifier, L1VaultMockGovernance} from "../Ethereum/L1VaultMocks.sol";

interface IVerifyLike {
    function verifyProof(bytes32, bytes calldata, bytes calldata) external view;
}

/// @notice A CALL-routing verifier with a mutable target (shape of SP1VerifierGateway /
///         RiscZeroVerifierRouter): no DELEGATECALL, so it passes the C-11 opcode scan, and its
///         runtime code hash never changes when the route changes.
contract MutableRouter {
    address public owner = msg.sender;
    address public target;

    function setTarget(address t) external {
        require(msg.sender == owner);
        target = t;
    }

    function verifyProof(bytes32 k, bytes calldata pv, bytes calldata proof) external view {
        IVerifyLike(target).verifyProof(k, pv, proof);
    }

    function verify(bytes calldata, bytes32, bytes32) external view {
        require(target != address(0));
    }
}

contract RejectAll {
    function verifyProof(bytes32, bytes calldata, bytes calldata) external pure {
        revert("reject");
    }
}

contract AcceptAll {
    function verifyProof(bytes32, bytes calldata, bytes calldata) external pure {}
}

/// @notice Minimal C-11 config surface (verifiers chosen by the test).
contract CfgAtm {
    address public vault;
    address public sp1Verifier;
    address public riscZeroVerifier;
    bytes32 public constant batchProgramVKey = keccak256("b");
    bytes32 public constant keepAliveProgramVKey = keccak256("k");
    bytes32 public constant batchImageId = keccak256("bi");
    bytes32 public constant keepAliveImageId = keccak256("ki");
    bytes32 public constant genesisAnchorsDigest = keccak256("g");
    /// @dev code-size split: real stateless decoder (vault scans + pins it)
    address public immutable pvCodec = address(new NiuMetaBatchAtmPv(1, 1, 1, 1));

    constructor(address v, address s, address r) {
        vault = v;
        sp1Verifier = s;
        riscZeroVerifier = r;
    }

    function guardAuthority() external view returns (address) {
        return address(NiuMetaL1Vault(vault).pauseAuthority());
    }

    function governance() external view returns (address) {
        return NiuMetaL1Vault(vault).governance();
    }
}

contract ReviewC11PragueTest is L1VaultBase {
    address internal thief = address(0x7E1F);

    function _atmParams(address sp1, address r0) internal view returns (NiuMetaBatchAtm.Params memory p) {
        p.sp1Verifier = sp1;
        p.batchProgramVKey = keccak256("bv");
        p.keepAliveProgramVKey = keccak256("kv");
        p.riscZeroVerifier = r0;
        p.batchImageId = keccak256("bi");
        p.keepAliveImageId = keccak256("ki");
        p.chainId = block.chainid;
        p.networkId = keccak256("net");
        p.vault = address(vault);
        p.guardAuthority = address(auth);
        p.governance = address(gov);
        p.claimDelay = 1 hours;
        p.anchorDelay = 6 hours;
        p.largeClaimDelay = 1 days;
        p.largeThreshold = 10_000e6;
        p.d13SlopeBps = 10_000;
        p.unbondingSafetyMargin = 1 days;
        p.priorityWindow = 1 hours;
        p.dailyCapInitial = 100_000e6;
        p.dailyCapStep = 5_000e6;
        p.dailyCapFinal = 1_000_000e6;
        p.hourlyCapInitial = 20_000e6;
        p.hourlyCapStep = 1_000e6;
        p.hourlyCapFinal = 200_000e6;
        p.minWithdrawal = 10e6;
        p.tvlCapBps = 1250;
    }

    function _realAtm(address sp1, address r0) internal returns (NiuMetaBatchAtm a) {
        uint16[] memory shards = new uint16[](1);
        NiuMetaBatchAtm.Endpoint[] memory ends = new NiuMetaBatchAtm.Endpoint[](1);
        ends[0] = NiuMetaBatchAtm.Endpoint(1, keccak256("root"), keccak256("pk"), 1000, uint64(block.timestamp));
        a = new NiuMetaBatchAtm(_atmParams(sp1, r0), shards, ends);
    }

    /// @notice R-M2 (a) regression: an EIP-7702-delegated EOA (even delegating to the genuine atm
    ///         bytecode) is refused as atm.
    function test_regress_7702_eoaAtm_refused() public {
        NiuMetaBatchAtm impl =
            _realAtm(address(new L1VaultMockVerifier(1)), address(new L1VaultMockVerifier(2)));
        vault.atmConfigHash(address(impl)); // the genuine contract itself is installable
        uint256 pk = 0xA77AC4E2;
        address eoa = vm.addr(pk);
        vm.signAndAttachDelegation(address(impl), pk);
        assertEq(eoa.code.length, 23);
        vm.expectRevert(NiuMetaL1Vault.L1V_DelegatedAccount.selector);
        vault.atmConfigHash(eoa);
        vm.prank(address(gov));
        vm.expectRevert(NiuMetaL1Vault.L1V_DelegatedAccount.selector);
        vault.proposeAtm(eoa);
    }

    /// @notice R-M2 (b) regression: a 7702-delegated EOA is refused as governance by both constructors.
    function test_regress_7702_eoaGovernance_refused() public {
        uint256 pk = 0xD0D0;
        address eoaGov = vm.addr(pk);
        vm.signAndAttachDelegation(address(gov), pk);
        vm.expectRevert(NiuMetaL1Vault.L1V_DelegatedAccount.selector);
        new NiuMetaL1Vault(address(usdc), eoaGov, address(auth), address(0), NiuMetaL1Vault.BudgetParams(1, 0, 1), MIN_DEPOSIT_USDC6);
        NiuMetaBatchAtm.Params memory p = _atmParams(address(new L1VaultMockVerifier(1)), address(new L1VaultMockVerifier(2)));
        p.governance = eoaGov;
        uint16[] memory shards = new uint16[](1);
        NiuMetaBatchAtm.Endpoint[] memory ends = new NiuMetaBatchAtm.Endpoint[](1);
        ends[0] = NiuMetaBatchAtm.Endpoint(1, keccak256("root"), keccak256("pk"), 1000, uint64(block.timestamp));
        vm.expectRevert(NiuMetaBatchAtm.BA_BadConstructorArg.selector);
        new NiuMetaBatchAtm(p, shards, ends);
    }

    /// @notice R-M2 (c) / N-M3 regression: a router / gateway-shaped verifier (reads its route from
    ///         storage) fails the structural check.
    function test_regress_mutableRouterVerifier_refused() public {
        MutableRouter sp1 = new MutableRouter();
        MutableRouter r0 = new MutableRouter();
        NiuMetaBatchAtm a = _realAtm(address(sp1), address(r0));
        vm.prank(address(gov));
        vm.expectRevert(NiuMetaL1Vault.L1V_VerifierNotStateless.selector);
        vault.proposeAtm(address(a));
        // one honest + one router is refused too (dual verification: both must be direct)
        NiuMetaBatchAtm b = _realAtm(address(new L1VaultMockVerifier(1)), address(r0));
        vm.prank(address(gov));
        vm.expectRevert(NiuMetaL1Vault.L1V_VerifierNotStateless.selector);
        vault.proposeAtm(address(b));
    }

    /// @notice N-M3 regression: an EIP-7702 account as verifier is refused.
    function test_regress_7702_verifier_refused() public {
        uint256 pk = 0x7E7E;
        address eoaV = vm.addr(pk);
        vm.signAndAttachDelegation(address(new L1VaultMockVerifier(1)), pk);
        address r0v = address(new L1VaultMockVerifier(2));
        // the atm constructor refuses it …
        uint16[] memory shards = new uint16[](1);
        NiuMetaBatchAtm.Endpoint[] memory ends = new NiuMetaBatchAtm.Endpoint[](1);
        ends[0] = NiuMetaBatchAtm.Endpoint(1, keccak256("root"), keccak256("pk"), 1000, uint64(block.timestamp));
        NiuMetaBatchAtm.Params memory p = _atmParams(eoaV, r0v);
        vm.expectRevert(NiuMetaBatchAtm.BA_BadConstructorArg.selector);
        new NiuMetaBatchAtm(p, shards, ends);
        // … and so does the vault for any atm reporting it
        CfgAtm c = new CfgAtm(address(vault), eoaV, r0v);
        vm.prank(address(gov));
        vm.expectRevert(NiuMetaL1Vault.L1V_DelegatedAccount.selector);
        vault.proposeAtm(address(c));
    }

    /// @notice R-L1 regression: the genesis anchors and the governance are part of the pinned config.
    function test_regress_RL1_genesisAnchorsAndGovernancePinned() public {
        NiuMetaBatchAtm a = _realAtm(address(new L1VaultMockVerifier(1)), address(new L1VaultMockVerifier(2)));
        uint16[] memory shards = new uint16[](1);
        NiuMetaBatchAtm.Endpoint[] memory ends = new NiuMetaBatchAtm.Endpoint[](1);
        ends[0] = NiuMetaBatchAtm.Endpoint(1, keccak256("other root"), keccak256("pk"), 1000, uint64(block.timestamp));
        NiuMetaBatchAtm b = new NiuMetaBatchAtm(_atmParams(address(a.sp1Verifier()), address(a.riscZeroVerifier())), shards, ends);
        assertTrue(address(a).codehash != address(b).codehash, "digest is an immutable: codehash covers it too");
        assertTrue(a.genesisAnchorsDigest() != b.genesisAnchorsDigest());
        assertTrue(vault.atmConfigHash(address(a)) != vault.atmConfigHash(address(b)), "different trust root");
        NiuMetaBatchAtm.Params memory p = _atmParams(address(a.sp1Verifier()), address(a.riscZeroVerifier()));
        p.governance = address(new L1VaultMockGovernance());
        NiuMetaBatchAtm c = new NiuMetaBatchAtm(p, shards, ends);
        vm.expectRevert(NiuMetaL1Vault.L1V_AtmConfigMismatch.selector);
        vault.atmConfigHash(address(c));
    }
}
