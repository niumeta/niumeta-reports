// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {Test} from "forge-std/Test.sol";
import {BatchAtmBase} from "./BatchAtmBase.sol";
import {MIN_DEPOSIT_USDC6} from "./L1VaultMocks.sol";
import {
    BatchAtmMockSP1,
    BatchAtmMockRiscZero,
    BatchAtmMockGuardAuthority,
    BatchAtmMockGovernance
} from "./mocks/BatchAtmMocks.sol";
import {NiuMetaBatchAtm} from "../../src/Ethereum/NiuMetaBatchAtm.sol";
import {NiuMetaL1Vault} from "../../src/Ethereum/NiuMetaL1Vault.sol";
import {NiuMetaGovernanceExecutor} from "../../src/Ethereum/NiuMetaGovernanceExecutor.sol";

// ─────────────────────────────────────────────────────────────────────────────
// adversarial helpers
// ─────────────────────────────────────────────────────────────────────────────

/// @notice ERC-20 with a one-shot hook: on the next `transfer` / `transferFrom` it first calls an armed
///         target (before moving balances, the worst case for checks-effects-interactions), records the
///         outcome WITHOUT reverting, then completes the transfer. Models a token with transfer callbacks
///         (ERC-777-like) or a malicious token upgrade — mainnet USDC has no such hook.
contract HookToken {
    mapping(address => uint256) public balanceOf;
    mapping(address => mapping(address => uint256)) public allowance;
    address public target;
    bytes internal data;
    bool public fired;
    bool public lastOk;
    bytes public lastRet;

    function mint(address to, uint256 v) external {
        balanceOf[to] += v;
    }

    function arm(address t, bytes calldata d) external {
        target = t;
        data = d;
        fired = false;
    }

    function approve(address s, uint256 v) external returns (bool) {
        allowance[msg.sender][s] = v;
        return true;
    }

    function transfer(address to, uint256 v) external returns (bool) {
        _hook();
        _move(msg.sender, to, v);
        return true;
    }

    function transferFrom(address from, address to, uint256 v) external returns (bool) {
        _hook();
        require(allowance[from][msg.sender] >= v, "allowance");
        allowance[from][msg.sender] -= v;
        _move(from, to, v);
        return true;
    }

    function _move(address from, address to, uint256 v) internal {
        require(balanceOf[from] >= v, "balance");
        balanceOf[from] -= v;
        balanceOf[to] += v;
    }

    function _hook() internal {
        address t = target;
        if (t == address(0)) return;
        target = address(0); // one shot
        fired = true;
        (lastOk, lastRet) = t.call(data);
    }
}

/// @notice Call script shared by the malicious verifier / authority below (kept outside their code so the
///         etched runtime only carries an immutable pointer).
contract ReenterCfg {
    address public target;
    bytes public data;

    function set(address t, bytes calldata d) external {
        target = t;
        data = d;
    }
}

/// @notice Malicious "verifier": on `verifyProof` / `verify` it tries a state-changing call into the
///         configured target and bubbles that call's revert; if the call succeeded it would ACCEPT the
///         proof. The atm reaches verifiers by STATICCALL inside its own lock.
contract ReenteringVerifier {
    ReenterCfg public immutable cfg;

    constructor(ReenterCfg c) {
        cfg = c;
    }

    function _go() internal {
        (bool ok, bytes memory r) = cfg.target().call(cfg.data());
        if (!ok) {
            assembly {
                revert(add(r, 32), mload(r))
            }
        }
    }

    function verifyProof(bytes32, bytes calldata, bytes calldata) external {
        _go();
    }

    function verify(bytes calldata, bytes32, bytes32) external {
        _go();
    }

    /// @dev pause / guard authority surface: re-enter, then answer "quorum of 129 effective signers".
    function checkQuorum(address, bytes32, bytes calldata) external returns (uint8, uint16, uint8, uint256) {
        _go();
        return (0, 0, 1, 129);
    }
}

/// @notice Executor test doubles: a vault / atm whose governance entry points call back into the executor.
contract ReenteringGovTarget {
    NiuMetaGovernanceExecutor public ge;
    bytes internal data;
    bool public lastOk;
    bytes public lastRet;
    uint256 public calls;

    function setExecutor(NiuMetaGovernanceExecutor g) external {
        ge = g;
    }

    function arm(bytes calldata d) external {
        data = d;
    }

    function _reenter() internal {
        calls++;
        if (data.length != 0) (lastOk, lastRet) = address(ge).call(data);
    }

    // IGovVault
    function atm() external view returns (address) {
        return address(this);
    }

    function stopNonce() external pure returns (uint256) {
        return 0;
    }

    function atmConfigHash(address) external pure returns (bytes32) {
        return keccak256("cfg");
    }

    function solvency() external pure returns (uint256, uint256, uint256) {
        return (0, 0, 0);
    }

    function pause() external {
        _reenter();
    }

    function unpause() external {
        _reenter();
    }

    function proposeAtm(address) external returns (bytes32) {
        _reenter();
        return keccak256("cfg");
    }

    // IGovAtm
    function freezeNonce(uint16) external pure returns (uint256) {
        return 0;
    }

    function haltNonce() external pure returns (uint256) {
        return 0;
    }

    function unfreeze(uint16) external {
        _reenter();
    }

    function unhalt() external {
        _reenter();
    }
}

contract AcceptAllAuthority {
    function checkQuorum(address, bytes32, bytes calldata cosign) external pure returns (uint8, uint16, uint8, uint256) {
        return (0, abi.decode(cosign, (uint16)), 1, 129);
    }
}

// ─────────────────────────────────────────────────────────────────────────────
// vault + atm (real contracts, hook token)
// ─────────────────────────────────────────────────────────────────────────────

/// @notice Dedicated reentrancy suite (audit README §3 / §9 item 10). Surfaces:
///         (1) token callbacks during the vault's `transferFrom` (deposit) and `transfer` (payout, payoutMany);
///         (2) the atm's external calls to verifiers / pause-guard authority (STATICCALL) and to the vault;
///         (3) the governance executor's calls into the vault / atm (no lock: checks-effects-interactions).
///         Real `NiuMetaL1Vault` + real `NiuMetaBatchAtm` (mock proofs) unless stated.
contract ReentrancyTest is BatchAtmBase {
    NiuMetaL1Vault internal rv;
    HookToken internal tok;
    address internal depositor = address(0xD0D0);
    bytes32 internal constant PRINCIPAL = keccak256("principal");

    function setUp() public override {
        vm.chainId(1);
        vm.warp(1_800_000_000);
        sp1 = new BatchAtmMockSP1();
        r0 = new BatchAtmMockRiscZero();
        auth = new BatchAtmMockGuardAuthority(M);
        gov = new BatchAtmMockGovernance();
        tok = new HookToken();
        address predicted = vm.computeCreateAddress(address(this), vm.getNonce(address(this)) + 1);
        NiuMetaBatchAtm.Params memory p = _params();
        p.vault = predicted;
        _deployAtm(1, p);
        rv = new NiuMetaL1Vault(
            address(tok), address(gov), address(auth), address(atm), NiuMetaL1Vault.BudgetParams(1e27, 0, 1e27), MIN_DEPOSIT_USDC6
        );
        assertEq(address(rv), predicted);
        tok.mint(depositor, 10_000_000e6);
        vm.prank(depositor);
        tok.approve(address(rv), type(uint256).max);
        vm.prank(depositor);
        rv.deposit(1_000_000e6, PRINCIPAL);
    }

    function _err(bytes4 sel) internal pure returns (bytes memory) {
        return abi.encodeWithSelector(sel);
    }

    function _assertHookBlocked(bytes4 sel) internal view {
        assertTrue(tok.fired(), "hook fired");
        assertFalse(tok.lastOk(), "re-entry must fail");
        assertEq(tok.lastRet(), _err(sel), "revert reason");
    }

    function _batch(uint256 n, uint256 salt)
        internal
        returns (NiuMetaBatchAtm.Leaf[] memory ls, NiuMetaBatchAtm.BatchMeta memory m, bytes32[][] memory pr)
    {
        ls = _leaves(n, 1_000e6, 10e6, salt);
        (m, pr) = _submit(0, uint64(salt), 1, ls, address(0));
        vm.warp(_now() + 1 hours);
    }

    // ── (1a) deposit: token callback during transferFrom ─────────────────────

    function test_deposit_hookReentersEveryVaultEntryPoint_blocked() public {
        bytes[6] memory calls = [
            abi.encodeCall(NiuMetaL1Vault.deposit, (MIN_DEPOSIT_USDC6, PRINCIPAL)),
            abi.encodeCall(
                NiuMetaL1Vault.depositWithAuthorization,
                (depositor, MIN_DEPOSIT_USDC6, PRINCIPAL, 0, 0, 0, type(uint256).max, bytes32(0), 27, bytes32(0), bytes32(0))
            ),
            abi.encodeCall(NiuMetaL1Vault.checkInvariant, ()),
            abi.encodeCall(NiuMetaL1Vault.executeAtm, ()),
            abi.encodeCall(NiuMetaL1Vault.markVoided, (new bytes32[](1))),
            abi.encodeCall(
                NiuMetaL1Vault.payout, (keccak256("id"), depositor, 1e6, address(0), 0, uint16(0), type(uint256).max)
            )
        ];
        for (uint256 i = 0; i < calls.length; i++) {
            tok.arm(address(rv), calls[i]);
            uint256 before = rv.totalDeposited();
            vm.prank(depositor);
            rv.deposit(MIN_DEPOSIT_USDC6, PRINCIPAL);
            _assertHookBlocked(NiuMetaL1Vault.L1V_Reentrant.selector);
            assertEq(rv.totalDeposited(), before + MIN_DEPOSIT_USDC6, "outer deposit completes exactly once");
        }
    }

    function test_deposit_hookReentersPauseWithThreshold_blocked() public {
        NiuMetaL1Vault.PauseIntent memory it = NiuMetaL1Vault.PauseIntent({
            alertId: bytes32("re"), validAfter: uint64(_now() - 1), validBefore: uint64(_now() + 600)
        });
        tok.arm(address(rv), abi.encodeCall(NiuMetaL1Vault.pauseWithThreshold, (it, bytes(""))));
        vm.prank(depositor);
        rv.deposit(MIN_DEPOSIT_USDC6, PRINCIPAL);
        _assertHookBlocked(NiuMetaL1Vault.L1V_Reentrant.selector);
        assertFalse(rv.paused());
        assertFalse(rv.pauseAlertConsumed(bytes32("re")));
    }

    /// @dev Cross-contract: the hook calls the (unlocked) atm, whose vault call hits the vault lock.
    function test_deposit_hookClaimsThroughAtm_blockedAtVault_leafStaysClaimable() public {
        (NiuMetaBatchAtm.Leaf[] memory ls, NiuMetaBatchAtm.BatchMeta memory m, bytes32[][] memory pr) = _batch(2, 1);
        tok.arm(address(atm), abi.encodeCall(NiuMetaBatchAtm.claim, (m, ls[0], 0, pr[0])));
        vm.prank(depositor);
        rv.deposit(MIN_DEPOSIT_USDC6, PRINCIPAL);
        _assertHookBlocked(NiuMetaL1Vault.L1V_Reentrant.selector);
        assertFalse(lens.isClaimed(atm, 0, 1, 0), "inner claim fully rolled back");
        assertFalse(rv.withdrawalPaid(ls[0].withdrawalId));
        atm.claim(m, ls[0], 0, pr[0]);
        assertEq(tok.balanceOf(ls[0].recipient), 1_000e6);
    }

    /// @dev Governance-only vault functions are not lock-protected; a non-governance re-entry is refused by
    ///      access control (reachable only through the executor with ≥ 99/129 co-signatures; stop-only effects).
    function test_deposit_hookCallsGovernanceOnly_refusedByAccessControl() public {
        tok.arm(address(rv), abi.encodeCall(NiuMetaL1Vault.pause, ()));
        vm.prank(depositor);
        rv.deposit(MIN_DEPOSIT_USDC6, PRINCIPAL);
        _assertHookBlocked(NiuMetaL1Vault.L1V_NotGovernance.selector);
    }

    // ── (1b) payout: token callback during transfer ──────────────────────────

    /// @dev Re-entry call number `k` (0..6) into the atm, built against a fresh batch (ls, m, pr).
    function _atmCall(uint256 k, NiuMetaBatchAtm.Leaf[] memory ls, NiuMetaBatchAtm.BatchMeta memory m, bytes32[][] memory pr)
        internal
        view
        returns (bytes memory)
    {
        NiuMetaBatchAtm.AnchorState memory st = cur[0];
        NiuMetaBatchAtm.Leaf[] memory two = new NiuMetaBatchAtm.Leaf[](2);
        two[0] = ls[2];
        two[1] = ls[3];
        if (k == 0) return abi.encodeCall(NiuMetaBatchAtm.claim, (m, ls[1], 0, pr[1]));
        if (k == 1) return abi.encodeCall(NiuMetaBatchAtm.claimMany, (m, two, new uint256[](2), _flat(pr, 2, 2)));
        if (k == 2) return abi.encodeCall(NiuMetaBatchAtm.submitBatch, (bytes("ok"), R0OK, bytes(""), st));
        if (k == 3) {
            return abi.encodeCall(
                NiuMetaBatchAtm.keepAlive, (bytes("ok"), R0OK, bytes(""), new NiuMetaBatchAtm.AnchorState[](1))
            );
        }
        if (k == 4) return abi.encodeCall(NiuMetaBatchAtm.activateShard, (bytes("ok"), R0OK, bytes(""), st, st));
        if (k == 5) {
            NiuMetaBatchAtm.GuardIntent memory gi = _intent(1, 0, bytes32(0), 0, bytes32("g"));
            return abi.encodeCall(NiuMetaBatchAtm.guardWithThreshold, (gi, bytes(""), st, m));
        }
        return abi.encodeCall(NiuMetaBatchAtm.sealVoidedLeaves, (m, two, _flat(pr, 2, 2)));
    }

    /// @dev claim → vault.payout → token callback → every nonReentrant atm entry point: all refused by the atm
    ///      lock; the outer claim pays exactly once and the re-entered leaves stay unclaimed.
    function test_claim_hookReentersAtm_everyNonReentrantEntry_blocked() public {
        for (uint256 k = 0; k < 7; k++) {
            (NiuMetaBatchAtm.Leaf[] memory ls, NiuMetaBatchAtm.BatchMeta memory m, bytes32[][] memory pr) =
                _batch(4, 100 + k);
            tok.arm(address(atm), _atmCall(k, ls, m, pr));
            atm.claim(m, ls[0], 0, pr[0]);
            _assertHookBlocked(NiuMetaBatchAtm.BA_Reentrant.selector);
            assertEq(tok.balanceOf(ls[0].recipient), 1_000e6, "outer claim paid");
            assertEq(tok.balanceOf(ls[1].recipient) + tok.balanceOf(ls[2].recipient), 0, "re-entered leaves unpaid");
        }
    }

    function test_claim_hookReentersVault_blocked_midPayoutStateNotObservable() public {
        (NiuMetaBatchAtm.Leaf[] memory ls, NiuMetaBatchAtm.BatchMeta memory m, bytes32[][] memory pr) = _batch(2, 3);
        bytes[4] memory calls = [
            abi.encodeCall(NiuMetaL1Vault.checkInvariant, ()),
            abi.encodeCall(NiuMetaL1Vault.deposit, (MIN_DEPOSIT_USDC6, PRINCIPAL)),
            abi.encodeCall(
                NiuMetaL1Vault.payout, (ls[1].withdrawalId, address(tok), 1e6, address(0), 0, uint16(0), type(uint256).max)
            ),
            abi.encodeCall(NiuMetaL1Vault.markVoided, (new bytes32[](1)))
        ];
        uint256 paid0 = rv.totalPaidOut();
        for (uint256 i = 0; i < calls.length; i++) {
            if (i > 0) (ls, m, pr) = _batch(2, 200 + i);
            tok.arm(address(rv), calls[i]);
            atm.claim(m, ls[0], 0, pr[0]);
            _assertHookBlocked(NiuMetaL1Vault.L1V_Reentrant.selector);
        }
        assertEq(rv.totalPaidOut(), paid0 + 4 * 1_000e6, "each outer claim paid exactly once");
        assertFalse(rv.paused());
    }

    function test_claimMany_hookReentersClaimManyAndClaim_blocked_eachLeafPaidOnce() public {
        (NiuMetaBatchAtm.Leaf[] memory ls, NiuMetaBatchAtm.BatchMeta memory m, bytes32[][] memory pr) = _batch(4, 4);
        uint256[] memory fees = new uint256[](4);
        tok.arm(address(atm), abi.encodeCall(NiuMetaBatchAtm.claimMany, (m, ls, fees, _flat(pr, 0, 4))));
        uint256 n = atm.claimMany(m, ls, fees, _flat(pr, 0, 4));
        assertEq(n, 4);
        _assertHookBlocked(NiuMetaBatchAtm.BA_Reentrant.selector);
        for (uint256 i = 0; i < 4; i++) {
            assertEq(tok.balanceOf(ls[i].recipient), 1_000e6, "paid once");
        }
        // second call: everything already claimed ⇒ skipped, nothing paid
        assertEq(atm.claimMany(m, ls, fees, _flat(pr, 0, 4)), 0);
    }

    // ── (2) verifier / authority re-entry (STATICCALL inside the lock) ────────

    function _etchReentrant(address at, address target, bytes memory data) internal {
        ReenterCfg c = new ReenterCfg();
        c.set(target, data);
        vm.etch(at, address(new ReenteringVerifier(c)).code);
    }

    function test_verifier_reentersAtm_blocked_proofRejected() public {
        (NiuMetaBatchAtm.Leaf[] memory ls, NiuMetaBatchAtm.BatchMeta memory m, bytes32[][] memory pr) = _batch(1, 5);
        NiuMetaBatchAtm.Leaf[] memory nx = _leaves(1, 1_000e6, 0, 6);
        (bytes memory pv,) = _batchPv(0, 6, 1, nx, address(0));
        _etchReentrant(address(sp1), address(atm), abi.encodeCall(NiuMetaBatchAtm.claim, (m, ls[0], 0, pr[0])));
        vm.expectRevert(NiuMetaBatchAtm.BA_Reentrant.selector);
        atm.submitBatch("ok", R0OK, pv, cur[0]);
        assertFalse(lens.isClaimed(atm, 0, 5, 0));
    }

    function test_verifier_reentersVault_staticContextReverts_proofRejected() public {
        NiuMetaBatchAtm.Leaf[] memory nx = _leaves(1, 1_000e6, 0, 7);
        (bytes memory pv,) = _batchPv(0, 7, 1, nx, address(0));
        // vault not locked here, but the verifier runs under the atm's STATICCALL: any state write reverts
        _etchReentrant(address(r0), address(rv), abi.encodeCall(NiuMetaL1Vault.checkInvariant, ()));
        uint256 dep = rv.totalDeposited();
        vm.expectRevert();
        atm.submitBatch("ok", R0OK, pv, cur[0]);
        assertEq(rv.totalDeposited(), dep);
    }

    function test_guardAuthority_reentersAtm_blocked() public {
        (NiuMetaBatchAtm.Leaf[] memory ls, NiuMetaBatchAtm.BatchMeta memory m, bytes32[][] memory pr) = _batch(1, 8);
        NiuMetaBatchAtm.GuardIntent memory gi = _intent(1, 0, bytes32(0), 0, bytes32("g8"));
        _etchReentrant(address(auth), address(atm), abi.encodeCall(NiuMetaBatchAtm.claim, (m, ls[0], 0, pr[0])));
        bytes memory cs = _cosign(gi, 0);
        vm.expectRevert(NiuMetaBatchAtm.BA_Reentrant.selector);
        atm.guardWithThreshold(gi, cs, cur[0], m);
        assertFalse(atm.alertConsumed(bytes32("g8")));
    }

    function test_pauseAuthority_reentersVault_blocked() public {
        NiuMetaL1Vault.PauseIntent memory it = NiuMetaL1Vault.PauseIntent({
            alertId: bytes32("p9"), validAfter: uint64(_now() - 1), validBefore: uint64(_now() + 600)
        });
        _etchReentrant(address(auth), address(rv), abi.encodeCall(NiuMetaL1Vault.deposit, (MIN_DEPOSIT_USDC6, PRINCIPAL)));
        vm.expectRevert(NiuMetaL1Vault.L1V_Reentrant.selector);
        rv.pauseWithThreshold(it, bytes(""));
        assertFalse(rv.paused());
    }
}

// ─────────────────────────────────────────────────────────────────────────────
// (3) governance executor: no lock, checks-effects-interactions
// ─────────────────────────────────────────────────────────────────────────────

contract ExecutorReentrancyTest is Test {
    NiuMetaGovernanceExecutor internal ge;
    ReenteringGovTarget internal t;

    function setUp() public {
        vm.chainId(1);
        vm.warp(1_800_000_000);
        t = new ReenteringGovTarget();
        ge = new NiuMetaGovernanceExecutor(address(t), address(new AcceptAllAuthority()));
        t.setExecutor(ge);
    }

    function _action(uint64 seq, uint8 kind, address target, bytes32 arg) internal view returns (NiuMetaGovernanceExecutor.Action memory a) {
        a = NiuMetaGovernanceExecutor.Action({
            shard: 0,
            seq: seq,
            kind: kind,
            target: target,
            arg: arg,
            nonce: 0,
            codeHash: bytes32(0),
            configHash: bytes32(0),
            prevValidUntil: 0,
            validUntil: uint64(vm.getBlockTimestamp() + 30 days)
        });
    }

    /// @dev PAUSE executes inside `queue`; lastSeq / executed are written before the vault call.
    function test_queuePause_vaultReentersQueue_seqAlreadyConsumed() public {
        NiuMetaGovernanceExecutor.Action memory a = _action(1, 1, address(t), bytes32(0));
        bytes memory cs = abi.encode(uint16(0));
        t.arm(abi.encodeCall(NiuMetaGovernanceExecutor.queue, (a, cs)));
        bytes32 h = ge.queue(a, cs);
        assertEq(t.calls(), 1);
        assertFalse(t.lastOk());
        assertEq(t.lastRet(), abi.encodeWithSelector(NiuMetaGovernanceExecutor.GE_SeqNotIncreasing.selector));
        assertTrue(ge.executed(h));
    }

    /// @dev Every timelocked kind: `executed` is set before the target call, so a callback cannot run it twice.
    function test_execute_targetReentersExecute_alreadyExecuted() public {
        NiuMetaGovernanceExecutor.Action[4] memory as_ = [
            _action(1, 2, address(t), bytes32(0)), // UNPAUSE
            _action(2, 4, address(t), bytes32(0)), // UNFREEZE shard 0
            _action(3, 5, address(t), bytes32(0)), // UNHALT
            _action(4, 3, address(t), bytes32(uint256(uint160(address(t))))) // PROPOSE_ATM
        ];
        as_[3].codeHash = address(t).codehash;
        as_[3].configHash = keccak256("cfg");
        bytes memory cs = abi.encode(uint16(0));
        for (uint256 i = 0; i < 4; i++) {
            ge.queue(as_[i], cs);
        }
        vm.warp(vm.getBlockTimestamp() + 3 days);
        for (uint256 i = 0; i < 4; i++) {
            t.arm(abi.encodeCall(NiuMetaGovernanceExecutor.execute, (as_[i])));
            uint256 c0 = t.calls();
            ge.execute(as_[i]);
            assertEq(t.calls(), c0 + 1, "target ran exactly once");
            assertFalse(t.lastOk());
            assertEq(t.lastRet(), abi.encodeWithSelector(NiuMetaGovernanceExecutor.GE_AlreadyExecuted.selector));
        }
    }
}
