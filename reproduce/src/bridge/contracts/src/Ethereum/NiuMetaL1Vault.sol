// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {IL1VaultPayout} from "./IL1VaultPayout.sol";
import {IL1PauseAuthority} from "./IL1PauseAuthority.sol";
import {IL1AtmConfig} from "./IL1AtmConfig.sol";

/// @notice Mainnet USDC (FiatTokenV2_x) EIP-3009 receive surface (v, r, s overload).
interface IUSDCReceiveWithAuthorization {
    function receiveWithAuthorization(
        address from,
        address to,
        uint256 value,
        uint256 validAfter,
        uint256 validBefore,
        bytes32 nonce,
        uint8 v,
        bytes32 r,
        bytes32 s
    ) external;
}

/// @title NiuMetaL1Vault — NiuMeta Ethereum-mainnet USDC vault (P1 prototype, not audited)
///
/// @notice Holds bridged USDC. Deposits are recorded as **per-deposit storage commitments** so the
///         NiuMeta chain can verify each deposit with an MPT account + storage proof against a
///         finalized execution-layer `state_root` (design §4.1 / §4.3, no witness signatures).
///         Payouts are only executable by the registered batch-withdrawal contract (`atm`).
///
/// @dev Trust / authority model (no admin coin-moving path exists; user principle 2026-11-09):
///      - Not upgradeable, no proxy, no delegatecall, no rescue, no emergency withdraw, no parameter
///        setter. Every parameter is immutable; the deployer keeps NO power after construction.
///      - `governance` (immutable contract, GovernanceExecutor-equivalent) may only:
///        `pause` (last-line stop when no honest 44/129 quorum exists, e.g. a ≥ 99/129-compromised
///        committee), `unpause` (without it any pause is permanent) and `proposeAtm` (D-19 recovery /
///        upgrade of the withdrawal terminal; 3-day timelock). There is no cancel: a later
///        `proposeAtm` replaces the pending one. A pending proposal is invalidated only by a governance
///        `pause` or by a threshold pause meeting the R-H1 escalating threshold below; a `checkInvariant`
///        trip and a below-threshold threshold pause keep it.
///      - `pauseAuthority` (immutable, stateless `NiuMetaPauseAuthority`): ≥ 44/129 BLS co-signature
///        of the effective (or, G-4, previous) anchor committee of a shard of the CURRENT atm; anyone
///        may submit and pay to `pauseWithThreshold` (no reimbursement, C-16). R-H1: invalidating a
///        pending atm proposal needs 44 / 66 / 99 of 129 for the 1st / 2nd / 3rd-and-later
///        invalidation of the same config hash; a pause below the threshold still pauses but keeps the
///        proposal (and, R-M1, does not consume its alertId). `executeAtm` does not require unpaused.
///      - G-2 / U-6: independent rolling payout budget (any atm): a leaky bucket of capacity
///        C = max(2 × dailyCurve(day), outstanding × 25 %), refilled at C / 2 per 24 h. An atm that
///        respects its own (fixed-window) daily curve / 12.5 % TVL cap is never limited by it; a buggy
///        or malicious atm can move at most C at once and C / 2 per day sustained (≤ 1.5 C in any 24 h).
///      - R2-c: permissionless `checkInvariant()` pauses the vault when
///        `balanceOf(vault) + shortfallAck < totalDeposited − totalPaidOut`; every payout re-checks it
///        after its transfers and reverts on violation. `shortfallAck` is the shortfall governance
///        accepted at its last `unpause` (C-3: unpause never checks the invariant), so an already
///        acknowledged shortfall (e.g. a Circle seizure) cannot be used to re-pause forever; only a
///        NEW loss trips it. Nobody but the token (or a vault bug) can lower the vault balance, and all
///        internal flows keep the shortfall constant, so the check cannot be griefed into a false trip.
///      - Pause stops `deposit*`, `payout` and `payoutMany` only; it never moves funds. `unpause`
///        does NOT check `balanceOf ≥ totalDeposited − totalPaidOut` (C-3: with no recovery path, a
///        Circle seizure would otherwise lock everyone out forever; watchtower alert instead).
///      - `atm` replacement: governance proposal → fixed 3-day timelock (C-4: the vault's own,
///        un-bypassable floor) → anyone executes. A pause that bumps `pauseGeneration` after the
///        proposal invalidates it: a governance `pause`, or a threshold pause with ≥ 44 / 66 / 99 of
///        129 signers for the 1st / 2nd / 3rd-and-later invalidation of the same config hash (R-H1);
///        `checkInvariant` and below-threshold threshold pauses do not. At proposal (and for
///        `initialAtm` at construction) the vault checks the atm's configuration (C-11: `vault() ==
///        this`, `guardAuthority() == pauseAuthority`, `governance() == governance`, committed genesis
///        anchors, two distinct verifiers with code, non-zero distinct vkeys / image ids, a separate
///        `pvCodec` with code) and scans reachable opcodes: atm — DELEGATECALL / CALLCODE /
///        SELFDESTRUCT; verifiers and `pvCodec` (N-M3) — additionally SLOAD / SSTORE / TLOAD / TSTORE /
///        CREATE / CREATE2, and no EIP-7702 designator anywhere. It pins one config hash over all of
///        it plus the runtime code hashes of atm, verifiers and `pvCodec`, re-checked at execution
///        (see `ATM_FORBIDDEN` / `VERIFIER_FORBIDDEN` for the scan's scope).
///
/// @dev ── STORAGE LAYOUT (normative for the P2 NiuMeta in-chain verifier; no inheritance, declared
///      order below is the layout; verified by `test/Ethereum/L1VaultCommit.t.sol` with `vm.load`) ──
///
///      slot 0  `depositCommit`  mapping(uint64 depositId => bytes32 commit)
///              element slot  = keccak256(abi.encode(uint256(depositId), uint256(0)))
///              value         = commit (0 ⇒ no such deposit)
///      slot 1  packed: bits [0,64)    `depositCount`   uint64  (last assigned id; ids start at 1)
///                      bits [64,192)  `totalDeposited` uint128 (Σ net amounts committed)
///      slot 2  `totalPaidOut`  uint256 (Σ payouts, each = amount + fee)
///      slot 3  packed: bits [0,160)   `atm`             address
///                      bits [160,168) `paused`          bool
///                      bits [168,232) `pauseGeneration` uint64
///      slot 4  packed: bits [0,160)   `pendingAtm`      address
///                      bits [160,224) `pendingAtmReadyAt` uint64 (unix seconds)
///                      bits [224,256) unused
///      slot 5  `pendingAtmConfigHash` bytes32 (C-11: atm + verifiers + code hashes + vkeys / ids)
///      slot 6  `pendingAtmGeneration` uint64 (low 64 bits)
///      slot 7  `pauseAlertConsumed` mapping(bytes32 alertId => bool)
///      slot 8  `withdrawalPaid` mapping(bytes32 withdrawalId => bool) — global payout nullifier,
///              element slot = keccak256(abi.encode(withdrawalId, uint256(8))); survives atm replacement.
///              G-1 refund proof (NiuMeta side): storage value 0 at this slot in the state of a finalized
///              Ethereum block with timestamp > leaf.claimNotAfter ⇒ the leaf is never payable again
///              (every atm rejects `block.timestamp > claimNotAfter`); value 1 ⇒ paid.
///      slot 9  packed: bits [0,128) `budgetUsed` uint128 · bits [128,192) `budgetTime` uint64 (G-2)
///      slot 10 `shortfallAck` uint256 (R2-c)
///      slot 11 `atmVoidCount` mapping(bytes32 atmConfigHash => uint256) (U-9)
///      slot 12 `paidByShard` mapping(uint16 shard => uint256) gross paid per NiuMeta shard, all atms (R2-a)
///      slot 13 `withdrawalVoided` mapping(bytes32 withdrawalId => bool) — R-M3 permanent void set (all
///              atms); element slot = keccak256(abi.encode(withdrawalId, uint256(13))). A voided id is
///              never payable, so slot 8 stays 0 for it and the G-1 refund proof is unchanged. N-M2: an id
///              already paid is never recorded here (`markVoided` skips it). Early refund on NiuMeta (before
///              claim_not_after, user ruling 5th batch) MUST prove, in the state of ONE finalized block,
///              slot 8 == 0 AND slot 13 == 1 (= not paid so far and never payable from now on).
///      slot 14 `stopNonce` uint256 — G10-M1: incremented by every stop act (threshold pause incl. the
///              proposal-keeping kind, governance pause, `checkInvariant` trip). A governance UNPAUSE names
///              the nonce of the stop it lifts; any newer stop makes it stale.
///
///      commit = keccak256(abi.encode(
///          DEPOSIT_COMMIT_DOMAIN,   // bytes32 = keccak256("NiuMeta_L1VaultDepositCommit_v1")
///          block.chainid,           // uint256 (mainnet = 1)
///          address(this),           // address (left-padded to 32 B)
///          depositId,               // uint64
///          depositor,               // address — USDC source (`msg.sender` / EIP-3009 `from`)
///          targetPrincipal,         // bytes32 — NiuMeta Principal to credit
///          netAmount,               // uint256 — USDC base units actually credited (after relayer Fee)
///          block.number             // uint256 — execution-layer block of the deposit
///      ))                           // 8 × 32 B = 256 B preimage
///
///      Amount semantics: `deposit` ⇒ netAmount = amount. `depositWithAuthorization` ⇒
///      netAmount = value − relayerFee, relayerFee paid to `msg.sender` (the relayer).
///      `totalDeposited` sums netAmount; vault USDC balance == totalDeposited − totalPaidOut
///      (+ any USDC sent to the vault outside `deposit*`, which is never credited and is unrecoverable).
contract NiuMetaL1Vault is IL1VaultPayout {
    using SafeERC20 for IERC20;

    // ── constants ────────────────────────────────────────────────────────────
    bytes32 public constant DEPOSIT_COMMIT_DOMAIN = keccak256("NiuMeta_L1VaultDepositCommit_v1");
    bytes32 public constant DEPOSIT_AUTH_NONCE_DOMAIN = keccak256("NiuMeta_L1VaultDepositAuthNonce_v1");
    bytes32 public constant PAUSE_INTENT_DOMAIN = keccak256("NiuMeta_L1VaultPauseIntent_v2");
    uint256 public constant ATM_TIMELOCK = 3 days;
    /// @dev Mirrors BridgeLight pause intent span (1200 s).
    uint64 public constant MAX_PAUSE_INTENT_SPAN_SEC = 1200;
    /// @notice R-H1 (4th-batch ruling, replaces U-9): signers needed to invalidate a proposal whose
    ///         config hash was already invalidated 0 / 1 / ≥ 2 times: 44 / 66 / 99 of 129.
    uint256 public constant VOID_THRESHOLD_1 = 44;
    uint256 public constant VOID_THRESHOLD_2 = 66;
    uint256 public constant VOID_THRESHOLD_3 = 99;
    /// @notice G-2 / U-6 budget capacity: max(BUDGET_CURVE_MULT × dailyCurve, outstanding × BUDGET_TVL_BPS).
    uint256 public constant BUDGET_CURVE_MULT = 2;
    uint256 public constant BUDGET_TVL_BPS = 2500;

    // ── immutables ───────────────────────────────────────────────────────────
    IERC20 public immutable usdc;
    address public immutable governance;
    IL1PauseAuthority public immutable pauseAuthority;
    /// @notice G-2: daily curve of the vault budget (same values as the atm daily curve, C-8 P-4).
    uint256 public immutable budgetDailyInitial;
    uint256 public immutable budgetDailyStep;
    uint256 public immutable budgetDailyFinal;
    /// @notice Day 0 of the budget curve (vault deployment).
    uint256 public immutable budgetStart;
    /// @notice Smallest amount credited by one deposit (USDC, 6 decimals; C-8 P-11, user ruling
    ///         2026-11-10 #3: 2 USDC). Applies to the NET amount the commitment records: `deposit`'s
    ///         `amount`, `depositWithAuthorization`'s `value − relayerFee`. NiuMeta's claim floor
    ///         (shared fee rule, 1.001002 USDC) is pinned ≤ this value by a Rust test
    ///         (`mc_bridge::eth_l1` `vault_min_deposit_covers_claim_floor`), so every deposit the
    ///         vault accepts is claimable — a deposit is irreversible, a below-floor one would be lost.
    uint256 public immutable minDeposit;

    // ── storage (ORDER IS NORMATIVE, see layout above) ───────────────────────
    mapping(uint64 => bytes32) public depositCommit; // slot 0
    uint64 public depositCount; // slot 1 [0,64)
    uint128 public totalDeposited; // slot 1 [64,192)
    uint256 public totalPaidOut; // slot 2
    address public atm; // slot 3 [0,160)
    bool public paused; // slot 3 [160,168)
    uint64 public pauseGeneration; // slot 3 [168,232)
    address public pendingAtm; // slot 4 [0,160)
    uint64 public pendingAtmReadyAt; // slot 4 [160,224)
    bytes32 public pendingAtmConfigHash; // slot 5
    uint64 public pendingAtmGeneration; // slot 6
    mapping(bytes32 => bool) public pauseAlertConsumed; // slot 7
    mapping(bytes32 => bool) public withdrawalPaid; // slot 8
    uint128 public budgetUsed; // slot 9 [0,128)
    uint64 public budgetTime; // slot 9 [128,192)
    uint256 public shortfallAck; // slot 10
    mapping(bytes32 => uint256) public atmVoidCount; // slot 11
    mapping(uint16 => uint256) public paidByShard; // slot 12 (R2-a, all atms)
    mapping(bytes32 => bool) public withdrawalVoided; // slot 13 (R-M3, all atms)
    uint256 public stopNonce; // slot 14 (G10-M1: +1 on EVERY stop act — threshold void / keep, governance, invariant)

    // ── types ────────────────────────────────────────────────────────────────
    /// @notice G-2 budget curve (immutable; deploy with the atm's daily curve).
    struct BudgetParams {
        uint256 dailyInitial;
        uint256 dailyStep;
        uint256 dailyFinal;
    }

    struct PauseIntent {
        bytes32 alertId;
        uint64 validAfter;
        uint64 validBefore;
    }

    // ── events ───────────────────────────────────────────────────────────────
    event Deposited(
        uint64 indexed depositId,
        address indexed depositor,
        bytes32 indexed targetPrincipal,
        uint256 netAmount,
        uint256 relayerFee,
        address relayer,
        bytes32 commit
    );
    event Paused(address indexed by, bytes32 indexed alertId, uint64 generation);
    event Unpaused(address indexed by);
    event AtmProposed(address indexed newAtm, bytes32 configHash, uint64 readyAt, uint64 generation);
    event AtmUpdated(address indexed oldAtm, address indexed newAtm);
    /// @notice R-M3: the atm recorded these withdrawal ids as permanently voided.
    event WithdrawalsVoided(address indexed atm, bytes32[] ids);
    /// @notice R2-c: `checkInvariant` found a new shortfall and paused the vault.
    event InvariantTripped(address indexed by, uint256 balance, uint256 outstanding, uint256 shortfallAck);
    /// @notice U-9: a threshold pause (44..65 signers) left an already-once-invalidated proposal alive.
    event AtmProposalKept(address indexed pendingAtm, bytes32 configHash, uint256 signers);

    // ── errors ───────────────────────────────────────────────────────────────
    error L1V_ZeroAddress();
    error L1V_NotContract();
    error L1V_NotGovernance();
    error L1V_NotAtm();
    error L1V_Paused();
    error L1V_Reentrant();
    error L1V_ZeroAmount();
    error L1V_AmountTooLarge();
    error L1V_ZeroPrincipal();
    error L1V_ReceivedMismatch();
    error L1V_FeeExceedsMax();
    error L1V_ValueNotAboveFee();
    error L1V_BadRecipient();
    error L1V_BadFeeRecipient();
    error L1V_PayoutExceedsDeposits();
    error L1V_DepositCountOverflow();
    error L1V_ZeroAlertId();
    error L1V_AlertAlreadyConsumed();
    error L1V_IntentWindowInvalid();
    error L1V_IntentOutsideWindow();
    error L1V_CommitteeNotAcceptable();
    error L1V_ThresholdNotMet();
    error L1V_BadAtm();
    error L1V_NoPendingAtm();
    error L1V_TimelockNotExpired();
    error L1V_ProposalInvalidatedByPause();
    error L1V_CodehashChanged();
    error L1V_AtmConfigMismatch();
    error L1V_ForbiddenOpcode();
    error L1V_NotPaused();
    error L1V_ZeroWithdrawalId();
    error L1V_WithdrawalAlreadyPaid();
    error L1V_LengthMismatch();
    error L1V_BudgetExceeded();
    error L1V_InvariantViolated();
    error L1V_BadBudget();
    error L1V_SealedTotalExceeded();
    error L1V_WithdrawalVoided();
    error L1V_DelegatedAccount();
    error L1V_VerifierNotStateless();
    error L1V_BelowMinDeposit();
    error L1V_BadMinDeposit();

    // ── modifiers ────────────────────────────────────────────────────────────
    /// @dev Transient-storage lock (EIP-1153, cancun). Slot constant is outside the storage layout.
    bytes32 private constant _LOCK_SLOT = keccak256("NiuMeta.L1Vault.lock.v1");

    modifier nonReentrant() {
        bytes32 s = _LOCK_SLOT;
        uint256 locked;
        assembly {
            locked := tload(s)
        }
        if (locked != 0) revert L1V_Reentrant();
        assembly {
            tstore(s, 1)
        }
        _;
        assembly {
            tstore(s, 0)
        }
    }

    modifier whenNotPaused() {
        if (paused) revert L1V_Paused();
        _;
    }

    modifier onlyGovernance() {
        if (msg.sender != governance) revert L1V_NotGovernance();
        _;
    }

    /// @param initialAtm_ optional first atm (0 ⇒ none; then only `proposeAtm` + 3 days installs one).
    ///        Checked exactly like a proposal (C-11). Lets the bridge start without any governance
    ///        action; the deployer predicts this vault's address for the atm's immutable `vault`.
    /// @param budget_ G-2 curve (dailyInitial > 0, dailyFinal ≥ dailyInitial, dailyStep ≤ dailyFinal).
    /// @param minDeposit_ smallest net deposit (> 0; mainnet 2_000_000 = 2 USDC, C-8 P-11).
    constructor(
        address usdc_,
        address governance_,
        address pauseAuthority_,
        address initialAtm_,
        BudgetParams memory budget_,
        uint256 minDeposit_
    ) {
        if (usdc_ == address(0) || governance_ == address(0) || pauseAuthority_ == address(0)) {
            revert L1V_ZeroAddress();
        }
        if (usdc_.code.length == 0 || governance_.code.length == 0 || pauseAuthority_.code.length == 0) {
            revert L1V_NotContract();
        }
        // R-M2: EIP-7702 delegated EOAs are not contracts (their key holder can act directly)
        if (_isDelegated(usdc_) || _isDelegated(governance_) || _isDelegated(pauseAuthority_)) {
            revert L1V_DelegatedAccount();
        }
        usdc = IERC20(usdc_);
        governance = governance_;
        pauseAuthority = IL1PauseAuthority(pauseAuthority_);
        if (
            budget_.dailyInitial == 0 || budget_.dailyFinal < budget_.dailyInitial || budget_.dailyStep > budget_.dailyFinal
                || budget_.dailyFinal > type(uint96).max
        ) revert L1V_BadBudget();
        budgetDailyInitial = budget_.dailyInitial;
        budgetDailyStep = budget_.dailyStep;
        budgetDailyFinal = budget_.dailyFinal;
        budgetStart = block.timestamp;
        if (minDeposit_ == 0) revert L1V_BadMinDeposit();
        minDeposit = minDeposit_;
        if (initialAtm_ != address(0)) {
            _atmConfigHash(initialAtm_); // validates
            atm = initialAtm_;
            emit AtmUpdated(address(0), initialAtm_);
        }
    }

    /// @inheritdoc IL1VaultPayout
    function outstanding() external view returns (uint256) {
        return uint256(totalDeposited) - totalPaidOut;
    }

    // ─────────────────────────────────────────────────────────────────────────
    // deposits
    // ─────────────────────────────────────────────────────────────────────────

    /// @notice Deposit `amount` USDC (caller pays ETH; prior `approve` required) to be credited to
    ///         `targetPrincipal` on NiuMeta. Irreversible: no refund path exists.
    function deposit(uint256 amount, bytes32 targetPrincipal)
        external
        nonReentrant
        whenNotPaused
        returns (uint64 depositId)
    {
        if (amount < minDeposit) revert L1V_BelowMinDeposit();
        if (targetPrincipal == bytes32(0)) revert L1V_ZeroPrincipal();
        uint256 before = usdc.balanceOf(address(this));
        usdc.safeTransferFrom(msg.sender, address(this), amount);
        if (usdc.balanceOf(address(this)) - before != amount) revert L1V_ReceivedMismatch();
        depositId = _commit(msg.sender, targetPrincipal, amount, 0, address(0));
    }

    /// @notice Recompute the EIP-3009 nonce a depositor must sign for a relayed deposit (D-17).
    /// @dev nonce = keccak256(abi.encode(DEPOSIT_AUTH_NONCE_DOMAIN, block.chainid, address(this),
    ///                                    from, targetPrincipal, maxRelayerFee, salt))
    function depositAuthNonce(address from, bytes32 targetPrincipal, uint256 maxRelayerFee, bytes32 salt)
        public
        view
        returns (bytes32)
    {
        return keccak256(
            abi.encode(
                DEPOSIT_AUTH_NONCE_DOMAIN, block.chainid, address(this), from, targetPrincipal, maxRelayerFee, salt
            )
        );
    }

    /// @notice Relayed deposit for users without ETH (D-17). The user signs a USDC
    ///         `ReceiveWithAuthorization(from, to = this vault, value, validAfter, validBefore, nonce)`
    ///         where `nonce = depositAuthNonce(from, targetPrincipal, maxRelayerFee, salt)`.
    ///         The vault recomputes the nonce from call arguments, so a relayer altering
    ///         `targetPrincipal` or `maxRelayerFee` makes USDC signature verification fail.
    /// @param relayerFee Fee claimed by the caller (relayer); MUST be ≤ maxRelayerFee and < value.
    ///        Paid to `msg.sender` out of `value`; the commitment records `value − relayerFee`.
    function depositWithAuthorization(
        address from,
        uint256 value,
        bytes32 targetPrincipal,
        uint256 maxRelayerFee,
        uint256 relayerFee,
        uint256 validAfter,
        uint256 validBefore,
        bytes32 salt,
        uint8 v,
        bytes32 r,
        bytes32 s
    ) external nonReentrant whenNotPaused returns (uint64 depositId) {
        if (targetPrincipal == bytes32(0)) revert L1V_ZeroPrincipal();
        if (relayerFee > maxRelayerFee) revert L1V_FeeExceedsMax();
        if (value <= relayerFee) revert L1V_ValueNotAboveFee();
        unchecked {
            if (value - relayerFee < minDeposit) revert L1V_BelowMinDeposit();
        }
        bytes32 nonce = depositAuthNonce(from, targetPrincipal, maxRelayerFee, salt);
        uint256 before = usdc.balanceOf(address(this));
        IUSDCReceiveWithAuthorization(address(usdc)).receiveWithAuthorization(
            from, address(this), value, validAfter, validBefore, nonce, v, r, s
        );
        if (usdc.balanceOf(address(this)) - before != value) revert L1V_ReceivedMismatch();
        uint256 net;
        unchecked {
            net = value - relayerFee;
        }
        if (relayerFee != 0) {
            usdc.safeTransfer(msg.sender, relayerFee);
        }
        depositId = _commit(from, targetPrincipal, net, relayerFee, msg.sender);
    }

    function _commit(address depositor, bytes32 targetPrincipal, uint256 net, uint256 fee, address relayer)
        private
        returns (uint64 depositId)
    {
        uint128 total = totalDeposited;
        if (net > type(uint128).max - total) revert L1V_AmountTooLarge();
        uint64 count = depositCount;
        if (count == type(uint64).max) revert L1V_DepositCountOverflow();
        unchecked {
            depositId = count + 1;
            totalDeposited = total + uint128(net);
        }
        depositCount = depositId;
        bytes32 c = keccak256(
            abi.encode(
                DEPOSIT_COMMIT_DOMAIN,
                block.chainid,
                address(this),
                depositId,
                depositor,
                targetPrincipal,
                net,
                block.number
            )
        );
        depositCommit[depositId] = c;
        emit Deposited(depositId, depositor, targetPrincipal, net, fee, relayer, c);
    }

    // ─────────────────────────────────────────────────────────────────────────
    // payout
    // ─────────────────────────────────────────────────────────────────────────

    /// @inheritdoc IL1VaultPayout
    function payout(
        bytes32 withdrawalId,
        address to,
        uint256 amount,
        address feeTo,
        uint256 fee,
        uint16 shard,
        uint256 sealedCap
    ) external nonReentrant whenNotPaused {
        if (msg.sender != atm || msg.sender == address(0)) revert L1V_NotAtm();
        if (withdrawalId == bytes32(0)) revert L1V_ZeroWithdrawalId();
        if (withdrawalPaid[withdrawalId]) revert L1V_WithdrawalAlreadyPaid();
        if (withdrawalVoided[withdrawalId]) revert L1V_WithdrawalVoided();
        if (to == address(0) || to == address(this)) revert L1V_BadRecipient();
        if (amount == 0) revert L1V_ZeroAmount();
        if (fee != 0 && (feeTo == address(0) || feeTo == address(this))) revert L1V_BadFeeRecipient();
        uint256 paid = totalPaidOut + amount + fee;
        if (paid > totalDeposited) revert L1V_PayoutExceedsDeposits();
        _spendBudget(amount + fee);
        _bookShard(shard, amount + fee, sealedCap);
        withdrawalPaid[withdrawalId] = true;
        totalPaidOut = paid;
        usdc.safeTransfer(to, amount);
        if (fee != 0) usdc.safeTransfer(feeTo, fee);
        _checkSolvent();
        emit Payout(withdrawalId, msg.sender, to, amount, feeTo, fee);
    }

    /// @inheritdoc IL1VaultPayout
    function payoutMany(
        bytes32[] calldata ids,
        address[] calldata tos,
        uint256[] calldata amounts,
        address feeTo,
        uint256 totalFee,
        uint16 shard,
        uint256 sealedCap
    ) external nonReentrant whenNotPaused {
        if (msg.sender != atm || msg.sender == address(0)) revert L1V_NotAtm();
        uint256 n = ids.length;
        if (n == 0 || tos.length != n || amounts.length != n) revert L1V_LengthMismatch();
        if (totalFee != 0 && (feeTo == address(0) || feeTo == address(this))) revert L1V_BadFeeRecipient();
        // effects: every id nullified before any transfer (a duplicate inside the call hits the
        // nullifier set by its first occurrence and reverts the whole call)
        uint256 sum = totalFee;
        for (uint256 i = 0; i < n; i++) {
            bytes32 id = ids[i];
            if (id == bytes32(0)) revert L1V_ZeroWithdrawalId();
            if (withdrawalPaid[id]) revert L1V_WithdrawalAlreadyPaid();
            if (withdrawalVoided[id]) revert L1V_WithdrawalVoided();
            address to = tos[i];
            if (to == address(0) || to == address(this)) revert L1V_BadRecipient();
            uint256 a = amounts[i];
            if (a == 0) revert L1V_ZeroAmount();
            withdrawalPaid[id] = true;
            sum += a; // checked: overflow reverts
        }
        uint256 paid = totalPaidOut + sum;
        if (paid > totalDeposited) revert L1V_PayoutExceedsDeposits();
        _spendBudget(sum);
        _bookShard(shard, sum, sealedCap);
        totalPaidOut = paid;
        // interactions
        for (uint256 i = 0; i < n; i++) {
            usdc.safeTransfer(tos[i], amounts[i]);
            emit Payout(ids[i], msg.sender, tos[i], amounts[i], address(0), 0);
        }
        if (totalFee != 0) {
            usdc.safeTransfer(feeTo, totalFee);
            emit PayoutManyFee(msg.sender, feeTo, totalFee, n);
        }
        _checkSolvent();
    }

    /// @inheritdoc IL1VaultPayout
    function withdrawalBlocked(bytes32 id) external view returns (bool) {
        return withdrawalPaid[id] || withdrawalVoided[id];
    }

    /// @inheritdoc IL1VaultPayout
    function markVoided(bytes32[] calldata ids) external nonReentrant {
        if (msg.sender != atm || msg.sender == address(0)) revert L1V_NotAtm();
        for (uint256 i = 0; i < ids.length; i++) {
            bytes32 id = ids[i];
            if (!withdrawalPaid[id]) withdrawalVoided[id] = true; // N-M2: a paid id is never "voided"
        }
        emit WithdrawalsVoided(msg.sender, ids);
    }

    // ─────────────────────────────────────────────────────────────────────────
    // G-2 budget · R2-c invariant
    // ─────────────────────────────────────────────────────────────────────────

    /// @notice G-2 budget capacity now: max(2 × dailyCurve(day), outstanding × 25 %).
    function budgetCapacity() public view returns (uint256) {
        uint256 day = (block.timestamp - budgetStart) / 1 days;
        uint256 curve = budgetDailyInitial + budgetDailyStep * day;
        if (curve > budgetDailyFinal) curve = budgetDailyFinal;
        curve *= BUDGET_CURVE_MULT;
        uint256 tvl = ((uint256(totalDeposited) - totalPaidOut) * BUDGET_TVL_BPS) / 10_000;
        return tvl > curve ? tvl : curve;
    }

    /// @notice Budget still available right now (capacity − decayed usage).
    function budgetAvailable() external view returns (uint256) {
        uint256 cap = budgetCapacity();
        uint256 used = _decayedUsed(cap);
        return used >= cap ? 0 : cap - used;
    }

    function _decayedUsed(uint256 cap) private view returns (uint256) {
        uint256 used = budgetUsed;
        if (used == 0) return 0;
        uint256 leak = (cap / 2) * (block.timestamp - budgetTime) / 1 days;
        return used > leak ? used - leak : 0;
    }

    /// @dev Called before `totalPaidOut` changes (capacity uses the outstanding before this payout).
    function _spendBudget(uint256 gross) private {
        uint256 cap = budgetCapacity();
        uint256 used = _decayedUsed(cap) + gross;
        if (used > cap) revert L1V_BudgetExceeded();
        budgetUsed = uint128(used); // used ≤ cap ≤ max(2·uint96, uint128 total) fits
        budgetTime = uint64(block.timestamp);
    }

    /// @dev R2-a: per-shard gross paid over all atms must stay ≤ the proven sealed total.
    function _bookShard(uint16 shard, uint256 gross, uint256 sealedCap) private {
        uint256 p = paidByShard[shard] + gross;
        if (p > sealedCap) revert L1V_SealedTotalExceeded();
        paidByShard[shard] = p;
    }

    /// @notice Current (balance, outstanding, shortfall) — shortfall = max(outstanding − balance, 0).
    function solvency() public view returns (uint256 bal, uint256 out, uint256 shortfall) {
        bal = usdc.balanceOf(address(this));
        out = uint256(totalDeposited) - totalPaidOut;
        shortfall = out > bal ? out - bal : 0;
    }

    function _checkSolvent() private view {
        (,, uint256 shortfall) = solvency();
        if (shortfall > shortfallAck) revert L1V_InvariantViolated();
    }

    /// @notice R2-c: anyone may call. If the vault holds less than its accounting liability beyond the
    ///         shortfall governance already acknowledged, pause deposits and payouts at once. Does not
    ///         invalidate pending atm proposals (it is an accounting stop, not a co-signed alarm) and
    ///         never moves funds. Returns true iff it paused.
    function checkInvariant() external nonReentrant returns (bool tripped) {
        (uint256 bal, uint256 out, uint256 shortfall) = solvency();
        if (shortfall <= shortfallAck || paused) return false;
        paused = true;
        stopNonce++;
        emit InvariantTripped(msg.sender, bal, out, shortfallAck);
        return true;
    }

    // ─────────────────────────────────────────────────────────────────────────
    // pause
    // ─────────────────────────────────────────────────────────────────────────

    /// @notice Body hash the pause committee BLS-signs (v2: no authority epoch; the committee is
    ///         identified by the co-signature opening, C-1).
    function pauseIntentBodyHash(PauseIntent calldata intent) public view returns (bytes32) {
        return keccak256(
            abi.encode(
                PAUSE_INTENT_DOMAIN,
                block.chainid,
                address(this),
                intent.alertId,
                intent.validAfter,
                intent.validBefore
            )
        );
    }

    /// @notice Pause with a ≥ 44/129 co-signature of the effective anchor committee of a shard of the
    ///         current atm (C-1 / C-2). Anyone may submit (self-paid, no reimbursement — C-16).
    /// @dev Each `alertId` can trigger at most once (post-unpause replay of a still-valid bundle cannot
    ///      re-pause). A pause meeting the R-H1 threshold for the pending proposal's config hash (or any
///      threshold pause when no proposal is live) consumes the alertId and bumps `pauseGeneration`,
///      invalidating the pending atm proposal; a pause below that threshold pauses but keeps both.
    /// @param cosign  authority co-signature over `pauseIntentBodyHash(intent)` (format: authority docs)
    function pauseWithThreshold(PauseIntent calldata intent, bytes calldata cosign) external nonReentrant {
        if (intent.alertId == bytes32(0)) revert L1V_ZeroAlertId();
        if (pauseAlertConsumed[intent.alertId]) revert L1V_AlertAlreadyConsumed();
        if (
            intent.validAfter >= intent.validBefore
                || intent.validBefore - intent.validAfter > MAX_PAUSE_INTENT_SPAN_SEC
        ) revert L1V_IntentWindowInvalid();
        if (block.timestamp < intent.validAfter || block.timestamp > intent.validBefore) {
            revert L1V_IntentOutsideWindow();
        }
        // committee = effective anchor committee of a shard of the CURRENT atm (none ⇒ the
        // authority answers "not acceptable"; governance `pause` remains)
        (uint8 status,,, uint256 signers) = pauseAuthority.checkQuorum(atm, pauseIntentBodyHash(intent), cosign);
        if (status == 1) revert L1V_CommitteeNotAcceptable();
        if (status != 0) revert L1V_ThresholdNotMet();
        // R-H1: a live proposal survives a pause whose signer count is below the escalating
        // threshold for its config hash (44 → 66 → 99). R-M1: such a "keep" pause does NOT consume the
        // alertId, so a 44..98 front-run cannot burn the alertId of a later, larger co-signature
        // (replay of the same bundle can only re-pause within its ≤ 1 200 s window).
        address p = pendingAtm;
        if (p != address(0) && pendingAtmGeneration == pauseGeneration) {
            bytes32 h = pendingAtmConfigHash;
            uint256 voids = atmVoidCount[h];
            uint256 need = voids == 0 ? VOID_THRESHOLD_1 : (voids == 1 ? VOID_THRESHOLD_2 : VOID_THRESHOLD_3);
            if (signers < need) {
                paused = true;
                stopNonce++;
                emit AtmProposalKept(p, h, signers);
                emit Paused(msg.sender, intent.alertId, pauseGeneration);
                return;
            }
            atmVoidCount[h] = voids + 1;
        }
        pauseAlertConsumed[intent.alertId] = true;
        _pause(intent.alertId);
    }

    /// @notice Governance pause (no alert id). Necessary as the last-line stop when no honest
    ///         44/129 quorum exists in any effective committee.
    function pause() external onlyGovernance {
        _pause(bytes32(0));
    }

    /// @notice Governance-only unpause. Necessary: without it every pause (including a griefing
    ///         threshold pause) would be permanent. No balance-invariant check (C-3).
    function unpause() external onlyGovernance {
        if (!paused) revert L1V_NotPaused();
        paused = false;
        // R2-c: the shortfall governance accepts now; only a further loss can trip `checkInvariant`
        (,, uint256 shortfall) = solvency();
        shortfallAck = shortfall;
        emit Unpaused(msg.sender);
    }

    function _pause(bytes32 alertId) private {
        paused = true;
        stopNonce++;
        uint64 g;
        unchecked {
            g = pauseGeneration + 1;
        }
        pauseGeneration = g;
        emit Paused(msg.sender, alertId, g);
    }

    // ─────────────────────────────────────────────────────────────────────────
    // atm replacement (propose → 3 days → execute)
    // ─────────────────────────────────────────────────────────────────────────

    /// @notice D-19: propose a new atm (governance). Replaces any pending proposal (there is no
    ///         separate cancel). Executable by anyone after `ATM_TIMELOCK` if no pause happened since.
    /// @return h the pinned C-11 config hash. H-1 (audit 2026-11-11): the governance executor compares it
    ///         with the DAO-signed value and reverts the whole transaction on mismatch, so the structural
    ///         scan runs once per proposal transaction (a second scan exceeded the EIP-7825 2^24 cap).
    function proposeAtm(address newAtm) external onlyGovernance returns (bytes32 h) {
        if (newAtm == atm) revert L1V_BadAtm();
        h = _atmConfigHash(newAtm);
        uint64 readyAt = uint64(block.timestamp + ATM_TIMELOCK);
        uint64 g = pauseGeneration;
        pendingAtm = newAtm;
        pendingAtmReadyAt = readyAt;
        pendingAtmConfigHash = h;
        pendingAtmGeneration = g;
        emit AtmProposed(newAtm, h, readyAt, g);
    }

    /// @notice Permissionless once the timelock has elapsed and no pause happened since proposal.
    function executeAtm() external nonReentrant {
        address p = pendingAtm;
        if (p == address(0)) revert L1V_NoPendingAtm();
        if (block.timestamp < pendingAtmReadyAt) revert L1V_TimelockNotExpired();
        if (pendingAtmGeneration != pauseGeneration) revert L1V_ProposalInvalidatedByPause();
        if (_atmConfigHashNoScan(p) != pendingAtmConfigHash) revert L1V_CodehashChanged();
        address old = atm;
        atm = p;
        _clearPending();
        emit AtmUpdated(old, p);
    }

    /// @notice C-11 config hash of a candidate atm (reverts if the candidate is not installable).
    function atmConfigHash(address a) external view returns (bytes32) {
        return _atmConfigHash(a);
    }

    function _atmConfigHash(address a) private view returns (bytes32 h) {
        if (a == address(0) || a == address(this) || a == address(usdc)) revert L1V_BadAtm();
        if (a.code.length == 0) revert L1V_NotContract();
        if (_isDelegated(a)) revert L1V_DelegatedAccount(); // R-M2 (a)
        IL1AtmConfig c = IL1AtmConfig(a);
        if (
            c.vault() != address(this) || c.guardAuthority() != address(pauseAuthority) || c.governance() != governance
                || c.genesisAnchorsDigest() == bytes32(0)
        ) {
            revert L1V_AtmConfigMismatch(); // R-L1: same governance; genesis anchors committed
        }
        address sp1 = c.sp1Verifier();
        address r0 = c.riscZeroVerifier();
        if (sp1 == r0 || sp1.code.length == 0 || r0.code.length == 0 || sp1 == a || r0 == a) {
            revert L1V_AtmConfigMismatch();
        }
        bytes32 bv = c.batchProgramVKey();
        bytes32 kv = c.keepAliveProgramVKey();
        bytes32 bi = c.batchImageId();
        bytes32 ki = c.keepAliveImageId();
        if (bv == bytes32(0) || kv == bytes32(0) || bv == kv || bi == bytes32(0) || ki == bytes32(0) || bi == ki) {
            revert L1V_AtmConfigMismatch();
        }
        // no proxy / no delegated code anywhere on the payout-authority path. H-1: each code is swept
        // once; `_reachableOps` returns the set of reachable opcodes, so the atm-set and verifier-set
        // checks below are the same tests as before (VERIFIER_FORBIDDEN ⊇ ATM_FORBIDDEN, reachability
        // does not depend on the mask), in the same order with the same errors.
        uint256 sp1Ops = _reachableOps(sp1);
        uint256 r0Ops = _reachableOps(r0);
        if ((_reachableOps(a) | sp1Ops | r0Ops) & ATM_FORBIDDEN != 0) revert L1V_ForbiddenOpcode();
        // N-M3 (5th-batch ruling, replaces the R-M2 codehash pins): reject the known upgradeable-
        // infrastructure patterns for verifiers — 7702 designator, reachable SLOAD / SSTORE / TLOAD /
        // TSTORE / CREATE / CREATE2 (and DELEGATECALL / CALLCODE / SELFDESTRUCT, above). A storage-routed
        // router / gateway is refused; a new direct verifier release can be installed through D-19. This
        // is NOT a statelessness proof (see VERIFIER_FORBIDDEN); codehashes stay in the config hash for
        // the 3-day public review.
        if (_isDelegated(sp1) || _isDelegated(r0)) revert L1V_DelegatedAccount();
        if ((sp1Ops | r0Ops) & VERIFIER_FORBIDDEN != 0) revert L1V_VerifierNotStateless();
        // code-size split (2026-11-09): the atm's stateless public-values / claim-path decoder is on the
        // payout-authority path (view calls only) ⇒ same structural rules as a verifier, code hash pinned
        address pv = c.pvCodec();
        if (pv == a || pv == sp1 || pv == r0 || pv == address(this) || pv.code.length == 0) {
            revert L1V_AtmConfigMismatch();
        }
        if (_isDelegated(pv)) revert L1V_DelegatedAccount();
        if (_reachableOps(pv) & VERIFIER_FORBIDDEN != 0) revert L1V_VerifierNotStateless();
        h = _hashConfig(a, sp1, r0, bv, kv, bi, ki);
    }

    /// @dev EIP-7702 delegation designator: runtime code `0xef0100 ‖ address` (23 bytes).
    function _isDelegated(address a) private view returns (bool d) {
        assembly ("memory-safe") {
            if eq(extcodesize(a), 23) {
                let p := mload(0x40)
                extcodecopy(a, p, 0, 3)
                d := eq(shr(232, mload(p)), 0xef0100)
            }
        }
    }

    /// @dev Re-derive the pinned hash at execution (code hashes cannot change without a new hash;
    ///      the opcode scan is not repeated: any code change already changes a code hash).
    function _atmConfigHashNoScan(address a) private view returns (bytes32) {
        IL1AtmConfig c = IL1AtmConfig(a);
        return _hashConfig(
            a,
            c.sp1Verifier(),
            c.riscZeroVerifier(),
            c.batchProgramVKey(),
            c.keepAliveProgramVKey(),
            c.batchImageId(),
            c.keepAliveImageId()
        );
    }

    function _hashConfig(address a, address sp1, address r0, bytes32 bv, bytes32 kv, bytes32 bi, bytes32 ki)
        private
        view
        returns (bytes32)
    {
        // R-L1: the atm's genesis anchors (storage, not in its codehash) are part of the pinned config
        bytes32 gd = IL1AtmConfig(a).genesisAnchorsDigest();
        address pv = IL1AtmConfig(a).pvCodec();
        return keccak256(
            abi.encode(a, a.codehash, sp1, sp1.codehash, r0, r0.codehash, bv, kv, bi, ki, gd, pv, pv.codehash)
        );
    }

    /// @dev Opcode masks (bit `op` set ⇒ forbidden when reachable).
    ///      atm / verifiers: DELEGATECALL 0xf4, CALLCODE 0xf2, SELFDESTRUCT 0xff.
    uint256 private constant ATM_FORBIDDEN = (1 << 0xf4) | (1 << 0xf2) | (1 << 0xff);
    ///      verifiers additionally: SLOAD 0x54, SSTORE 0x55, TLOAD 0x5c, TSTORE 0x5d (F5-L1: a transient
    ///      flag set earlier in the same transaction would flip a STATICCALL verify), CREATE 0xf0, CREATE2
    ///      0xf5 (a spawned child could hold mutable state at a deterministic address). MCOPY 0x5e is
    ///      memory-only and irrelevant. Plain CALL / STATICCALL stay allowed (precompiles).
    ///      SCOPE (F5-L1): this rejects the KNOWN upgradeable-infrastructure patterns (storage-routed
    ///      routers / gateways, proxies, 7702 accounts, transient-flag backdoors); it does NOT prove a
    ///      verifier stateless. Behaviour driven by other inputs — an immutable pointer to a mutable
    ///      registry read via STATICCALL, TIMESTAMP / NUMBER, BALANCE, EXTCODE*, BLOCKHASH / PREVRANDAO —
    ///      cannot be excluded by a scan and is left to the 3-day public review of the proposal (accepted
    ///      residual; the verifier codehashes are in the pinned config hash).
    uint256 private constant VERIFIER_FORBIDDEN =
        ATM_FORBIDDEN | (1 << 0x54) | (1 << 0x55) | (1 << 0x5c) | (1 << 0x5d) | (1 << 0xf0) | (1 << 0xf5);

    /// @dev Linear EVM sweep with reachability: code after a terminating opcode (STOP, JUMP,
    ///      RETURN, REVERT, INVALID, SELFDESTRUCT) is unreachable until the next JUMPDEST (jump
    ///      targets can only be JUMPDESTs at opcode boundaries; PUSH data is skipped exactly as the
    ///      EVM's jumpdest analysis does; a PUSH truncated by the end of the code ends the sweep).
    ///      Returns the set of reachable opcodes (bit `op` set ⇔ `op` occurs at a reachable opcode
    ///      boundary); callers mask it with `ATM_FORBIDDEN` / `VERIFIER_FORBIDDEN`.
    ///      Trailing metadata after INVALID is ignored unless it happens to contain a JUMPDEST
    ///      followed by a forbidden byte before a terminator (then: false positive, recompile).
    ///      H-1 (audit 2026-11-11): branch-free body (terminator set as a bit mask instead of a switch,
    ///      PUSH skip as arithmetic), one sweep per code. Per opcode position, in order: JUMPDEST ⇒
    ///      reachable; record `op` if reachable; terminator ⇒ unreachable; skip PUSH data — exactly the
    ///      previous `_hasReachable(a, mask)` state machine, which returned `ops & mask != 0` (proved
    ///      by the differential tests in `test/Ethereum/VaultScanEquivalence.t.sol`).
    function _reachableOps(address a) private view returns (uint256 ops) {
        assembly ("memory-safe") {
            let size := extcodesize(a)
            let ptr := mload(0x40)
            extcodecopy(a, ptr, 0, size)
            let end := add(ptr, size)
            // bit op set ⇔ op does NOT terminate: all except STOP 0x00, JUMP 0x56, RETURN 0xf3,
            // REVERT 0xfd, INVALID 0xfe, SELFDESTRUCT 0xff
            let live := not(or(or(or(1, shl(0x56, 1)), or(shl(0xf3, 1), shl(0xfd, 1))), or(shl(0xfe, 1), shl(0xff, 1))))
            let r := 1
            for { let i := ptr } lt(i, end) {} {
                let op := byte(0, mload(i))
                r := or(r, eq(op, 0x5b))
                ops := or(ops, shl(op, r))
                r := and(r, shr(op, live))
                // PUSH1..PUSH32 (0x60..0x7f): skip op − 0x5f immediate bytes (sub wraps below 0x60)
                i := add(i, add(1, mul(lt(sub(op, 0x60), 32), sub(op, 0x5f))))
            }
        }
    }

    function _clearPending() private {
        pendingAtm = address(0);
        pendingAtmReadyAt = 0;
        pendingAtmConfigHash = bytes32(0);
        pendingAtmGeneration = 0;
    }
}
