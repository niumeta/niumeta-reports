// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {NiuMetaBatchAtmPv} from "../../src/Ethereum/NiuMetaBatchAtmPv.sol";

// Independent security review of the 5th fix batch (7cc62b451 / e33012f95, 2026-11-09, T3).
// PoCs for NEW issues, turned into regression tests by fix batch 6 (residual kept, labelled). Run: forge test --match-path 'test/review/ReviewFix5.t.sol' --out out-review --cache-path cache-review

import {NiuMetaBatchAtm} from "../../src/Ethereum/NiuMetaBatchAtm.sol";
import {NiuMetaL1Vault} from "../../src/Ethereum/NiuMetaL1Vault.sol";
import {BatchAtmBase} from "../Ethereum/BatchAtmBase.sol";
import {L1VaultBase} from "../Ethereum/L1VaultBase.sol";
import {L1VaultMockVerifier} from "../Ethereum/L1VaultMocks.sol";

contract ReviewFix5AtmTest is BatchAtmBase {
    function _void(NiuMetaBatchAtm.BatchMeta memory m, bytes32 alert) internal {
        _guard(_intent(uint8(3), m.shard, lens.batchMetaHash(atm, m), m.batchSeq, alert), m);
    }

    /// @notice F5-M1 regression: counts are per voided batch. Sealing leaves of an old, expired voided
    ///         batch A drops A's own remaining count only; batch B (voided later) stays unsealed, the shard
    ///         stays frozen until B is sealed (or expires), and B's leaves are never payable.
    function test_regress_F5M1_staleSealCannotDrainNewerVoid() public {
        NiuMetaBatchAtm.Leaf[] memory a = _leaves(4, 10e6, 0, 21);
        pvStatusTime = uint64(_now() - 31 days);
        for (uint256 i = 0; i < 4; i++) {
            a[i].claimNotAfter = uint64(_now() - 1 days); // within A's status_time + 30 d
        }
        (NiuMetaBatchAtm.BatchMeta memory ma, bytes32[][] memory pa) = _submit(0, 1, 1, a, address(0));
        pvStatusTime = 0;
        _void(ma, keccak256("void-A"));
        vm.prank(address(gov));
        atm.unfreeze(0); // A expired ⇒ allowed without sealing (N-M1)

        NiuMetaBatchAtm.Leaf[] memory b = _leaves(2, 100e6, 0, 22);
        (NiuMetaBatchAtm.BatchMeta memory mb, bytes32[][] memory pb) = _submit(0, 2, 1, b, address(0));
        _void(mb, keccak256("void-B"));
        assertEq(atm.batchUnsealed(lens.batchKey(atm, 0, 2)), 2);

        // sealing two leaves of the OLD batch A only drops A's own (expired) count
        NiuMetaBatchAtm.Leaf[] memory two = new NiuMetaBatchAtm.Leaf[](2);
        two[0] = a[0];
        two[1] = a[1];
        vm.prank(address(0xBAD));
        atm.sealVoidedLeaves(ma, two, _flat(pa, 0, 2));
        assertEq(atm.batchUnsealed(lens.batchKey(atm, 0, 1)), 0, "A dropped");
        assertEq(atm.voidUnsealed(0), 2, "B untouched");
        assertTrue(vault.withdrawalVoided(a[0].withdrawalId), "A's leaves still recorded");
        vm.prank(address(gov));
        vm.expectRevert(NiuMetaBatchAtm.BA_VoidNotSealed.selector);
        atm.unfreeze(0);

        // B sealed ⇒ unfreeze; B re-proved ⇒ never payable
        atm.sealVoidedLeaves(mb, b, _flat(pb, 0, 2));
        vm.prank(address(gov));
        atm.unfreeze(0);
        (NiuMetaBatchAtm.BatchMeta memory mb2, bytes32[][] memory pb2) = _submit(0, 3, 1, b, address(0));
        vm.warp(_now() + 1 hours);
        vm.expectRevert(bytes("voided"));
        atm.claim(mb2, b[0], 0, pb2[0]);
    }

    /// @notice F5-L2 regression: with a matured but never-promoted pending, the stored effective
    ///         committee keeps PREV_GRACE (1 h) of stop rights, so it can still VOID_PENDING (C-14) and the
    ///         batches of that pending become unclaimable.
    function test_regress_F5L2_unpromotedMaturedPending_graceHour() public {
        NiuMetaBatchAtm.Endpoint memory e1 = eps[0][1];
        vm.warp(_now() + atm.maxAnchorAge() - 1 hours);
        NiuMetaBatchAtm.Leaf[] memory ls = _leaves(1, 100e6, 0, 31);
        (NiuMetaBatchAtm.BatchMeta memory m, bytes32[][] memory pr) = _submit(0, 1, 2, ls, address(0)); // case (b)
        vm.warp(uint256(m.readyAt) + 10 minutes);
        assertEq(atm.committeeRole(0, cur[0], e1), uint8(1), "base committee within the grace hour");
        assertEq(atm.committeeRole(0, cur[0], eps[0][2]), uint8(0), "pending: never acceptable");
        _guard(_intent(uint8(2), 0, curV[0].pendCommit, curV[0].seq, keccak256("void-matured")), noMeta);
        vm.prank(address(gov));
        atm.unfreeze(0);
        vm.expectRevert(NiuMetaBatchAtm.BA_TransitionVoided.selector);
        atm.claim(m, ls[0], 0, pr[0]);
        // the grace ends 1 h after the window
        vm.warp(uint256(m.readyAt) + 1 hours + 1);
        assertEq(atm.committeeRole(0, cur[0], e1), uint8(0));
    }

    NiuMetaBatchAtm.BatchMeta internal noMeta;
}

/// @notice Transient-storage backdoor: no SLOAD / SSTORE / CREATE*, so it passes the N-M3 scan.
///         In one transaction: `arm()` (TSTORE) then any atm call — `verifyProof` (STATICCALL, TLOAD)
///         now accepts every proof.
contract TransientBackdoorVerifier {
    function arm() external {
        assembly {
            tstore(0, 1)
        }
    }

    function verifyProof(bytes32, bytes calldata, bytes calldata) external view {
        assembly {
            if iszero(tload(0)) { revert(0, 0) }
        }
    }
}

/// @notice Immutable pointer to a mutable registry (the documented residual): stateless itself.
contract RouteRegistry {
    address public owner = msg.sender;
    address public route;

    function set(address r) external {
        require(msg.sender == owner);
        route = r;
    }
}

interface IRoute {
    function route() external view returns (address);
}

interface IVerify5 {
    function verifyProof(bytes32, bytes calldata, bytes calldata) external view;
}

contract ImmutablePointerRouter {
    address public immutable registry;

    constructor(address r) {
        registry = r;
    }

    function verifyProof(bytes32 k, bytes calldata pv, bytes calldata p) external view {
        IVerify5(IRoute(registry).route()).verifyProof(k, pv, p);
    }
}

contract Fix5CfgAtm {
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

    constructor(address v, address sp1) {
        vault = v;
        sp1Verifier = sp1;
        riscZeroVerifier = address(new L1VaultMockVerifier(2));
    }

    function guardAuthority() external view returns (address) {
        return address(NiuMetaL1Vault(vault).pauseAuthority());
    }

    function governance() external view returns (address) {
        return NiuMetaL1Vault(vault).governance();
    }
}

contract ReviewFix5VaultTest is L1VaultBase {
    /// @notice F5-L1 (a) regression: a verifier using transient storage (TLOAD / TSTORE) is refused.
    function test_regress_F5L1_transientStorageVerifier_refused() public {
        TransientBackdoorVerifier v = new TransientBackdoorVerifier();
        Fix5CfgAtm a = new Fix5CfgAtm(address(vault), address(v));
        vm.expectRevert(NiuMetaL1Vault.L1V_VerifierNotStateless.selector);
        vault.atmConfigHash(address(a));
    }

    /// @notice F5-L1 (b) — ACCEPTED residual (still passes; left to the 3-day public review). A stateless forwarder reading its route from an
    ///         immutable-address registry passes the scan; the route can be swapped during the 3-day
    ///         timelock without changing any code hash in the pinned config (R-M2 (c) re-opened, now only
    ///         guarded by public review).
    function test_residual_F5L1_immutablePointerRouter_routeSwapDuringTimelock() public {
        RouteRegistry reg = new RouteRegistry();
        reg.set(address(new L1VaultMockVerifier(9)));
        ImmutablePointerRouter r = new ImmutablePointerRouter(address(reg));
        Fix5CfgAtm a = new Fix5CfgAtm(address(vault), address(r));
        vm.prank(address(gov));
        vault.proposeAtm(address(a));
        reg.set(address(0xACCE97)); // route swapped while pending
        vm.warp(block.timestamp + 3 days);
        vault.executeAtm();
        assertEq(vault.atm(), address(a));
    }
}
