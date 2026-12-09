// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {IL1PauseAuthority} from "./IL1PauseAuthority.sol";

/// @notice The five governance entry points of the vault / atm (and the views the executor reads).
interface IGovVault {
    function atm() external view returns (address);
    function stopNonce() external view returns (uint256);
    function solvency() external view returns (uint256 bal, uint256 out, uint256 shortfall);
    function pause() external;
    function unpause() external;
    /// @dev returns the C-11 config hash the vault pinned (H-1: compared here, one scan per transaction)
    function proposeAtm(address newAtm) external returns (bytes32);
}

interface IGovAtm {
    function freezeNonce(uint16 shard) external view returns (uint256);
    function haltNonce() external view returns (uint256);
    function unfreeze(uint16 shard) external;
    function unhalt() external;
}

/// @title NiuMetaGovernanceExecutor — immutable `governance` of the NiuMeta Ethereum vault / atm (G-10 / U-4)
///
/// @notice The ONLY input is an authenticated NiuMeta DAO decision. Authentication (G-10 choice (b), user
///         ruling 2026-11-09): ≥ 99 / 129 BLS co-signature of the **effective** anchor committee of one shard
///         of the vault's CURRENT atm, verified by an immutable `NiuMetaGovernanceAuthority` — the pause
///         authority's code with a governance-only hash-to-curve DST (G10-L3), so a 44/129 stop signature can
///         never serve as governance. The committee only signs a body that is a **committed** NiuMeta record
///         `eth_gov_action_v1` written by a DAO `BridgeGovernanceAction` tag 5 proposal; the trust root is the
///         99 / 129 committee — the bar at which the vault already accepts an unconditional proposal void.
///
/// @dev Powers (nothing else is reachable — no generic call, no owner, no guardian, no setter, no upgrade,
///      no ETH handling):
///        PAUSE        vault.pause()                 executes at queue time (stop-only)
///        UNPAUSE      vault.unpause()               after TIMELOCK; arg = max shortfall the DAO accepts
///        PROPOSE_ATM  vault.proposeAtm(arg)         after TIMELOCK; codeHash / configHash bind the code
///                                                   (G10-L2; configHash = the hash the vault pins and
///                                                   returns, mismatch reverts — H-1); then the vault's
///                                                   own 3 days + R-H1 apply
///        UNFREEZE     atm.unfreeze(uint16(arg))     after TIMELOCK; target = current atm
///        UNHALT       atm.unhalt()                  after TIMELOCK; target = current atm
///      G10-M1: a lifting action names `nonce` = the stop it lifts (vault `stopNonce`, atm
///      `freezeNonce[shard]`, atm `haltNonce`), checked equal at queue AND at execution — any newer stop (a
///      new alarm during the timelock) makes the queued lift stale. Non-lifting kinds carry nonce 0.
///      Cancellation: none in the executor; committee stop rights are untouched (and a new stop now also
///      kills any queued lift of the older stop); atm proposals are voided only at the vault (R-H1).
///
/// @dev Ordering (G10-L1): per shard, `seq` must be `lastSeq + 1`, EXCEPT that it may jump ahead when every
///      skipped record is already dead: the body carries `prevValidUntil` (= `validUntil` of record seq − 1,
///      written by NiuMeta L3; 0 for seq 1) and a jump requires `block.timestamp > prevValidUntil`. Since
///      `validUntil` is non-decreasing along seq, no still-queueable lower action can be skipped, so a higher
///      action can never kill a lower live one, and an unsigned / lost record cannot block the shard for more
///      than its own 7-day window.
///
/// @dev Body hash v2 (normative; NiuMeta L3 `mc_bridge::eth_l1::gov_action::eth_gov_action_body_hash`):
///      keccak256(abi.encode(ACTION_DOMAIN, chainid, executor, vault, shard, seq, kind, target, arg, nonce,
///      codeHash, configHash, prevValidUntil, validUntil)) = 14 × 32 B.
///
/// @dev Liveness boundary (G10-M2, accepted residual — user ruling 2026-11-09, batch 10; no long-range
///      fallback): governance needs the current atm to have an acceptable effective committee (anchor age
///      fence); if every anchor is past it there is no governance. Mitigated operationally (daily keep-alive,
///      anchor-age alert at 2 d, several independent provers, atm replacement started from anchor age 5 d).
///      The vault MUST be deployed with an `initialAtm`. Deployment order: pause authority → governance
///      authority → executor (predicted vault) → atm (guard authority = pause authority) → vault (pause
///      authority, initial atm); tooling MUST check `vault.governance() == executor` before funding.
contract NiuMetaGovernanceExecutor {
    uint8 public constant KIND_PAUSE = 1;
    uint8 public constant KIND_UNPAUSE = 2;
    uint8 public constant KIND_PROPOSE_ATM = 3;
    uint8 public constant KIND_UNFREEZE = 4;
    uint8 public constant KIND_UNHALT = 5;

    bytes32 public constant ACTION_DOMAIN = keccak256("NiuMeta_EthL1GovAction_v2");
    /// @notice U-4: 3-day timelock (all kinds except PAUSE).
    uint256 public constant TIMELOCK = 3 days;
    /// @notice Execution window after eta.
    uint256 public constant EXPIRY = 7 days;
    /// @notice ≥ 99 / 129 (= `committee_signer_threshold(129)` on NiuMeta, = vault `VOID_THRESHOLD_3`).
    uint256 public constant THRESHOLD = 99;
    uint8 internal constant ROLE_EFFECTIVE = 1;
    uint256 internal constant MAX_SHARD_ID = 39;

    struct Action {
        uint16 shard;
        uint64 seq;
        uint8 kind;
        address target;
        bytes32 arg;
        uint64 nonce;
        bytes32 codeHash;
        bytes32 configHash;
        uint64 prevValidUntil;
        uint64 validUntil;
    }

    IGovVault public immutable vault;
    IL1PauseAuthority public immutable authority;

    /// @notice Highest sequence number queued per signing shard.
    mapping(uint16 => uint64) public lastSeq;
    /// @notice action hash ⇒ eta (0 = never queued).
    mapping(bytes32 => uint256) public eta;
    /// @notice action hash ⇒ executed.
    mapping(bytes32 => bool) public executed;

    event ActionQueued(
        bytes32 indexed actionHash, uint16 indexed shard, uint64 seq, uint8 kind, address target, bytes32 arg, uint256 eta
    );
    event ActionExecuted(bytes32 indexed actionHash, uint8 kind);

    error GE_ZeroAddress();
    error GE_BadKind();
    error GE_BadArg();
    error GE_BadTarget();
    error GE_Expired();
    error GE_SeqNotIncreasing();
    error GE_SeqGap();
    error GE_CommitteeNotAcceptable();
    error GE_ThresholdNotMet();
    error GE_ShardMismatch();
    error GE_NotQueued();
    error GE_AlreadyExecuted();
    error GE_TimelockNotExpired();
    error GE_ExecutionWindowPassed();
    error GE_ShortfallExceedsAck();
    error GE_StaleStop();
    error GE_AtmCodeMismatch();

    constructor(address vault_, address authority_) {
        if (vault_ == address(0) || authority_ == address(0)) revert GE_ZeroAddress();
        vault = IGovVault(vault_);
        authority = IL1PauseAuthority(authority_);
    }

    /// @notice Normative body hash v2 the committee BLS-signs (governance DST; see contract docs).
    function actionHash(Action calldata a) public view returns (bytes32) {
        return keccak256(
            abi.encode(
                ACTION_DOMAIN,
                block.chainid,
                address(this),
                address(vault),
                a.shard,
                a.seq,
                a.kind,
                a.target,
                a.arg,
                a.nonce,
                a.codeHash,
                a.configHash,
                a.prevValidUntil,
                a.validUntil
            )
        );
    }

    /// @notice Queue (PAUSE: execute) an authenticated DAO action. Anyone may submit (self-paid).
    /// @param cosign `NiuMetaPauseAuthority.CoSign` over `actionHash(a)` (governance DST) by ≥ 99 members
    ///        of the effective committee of shard `a.shard` of the vault's current atm.
    function queue(Action calldata a, bytes calldata cosign) external returns (bytes32 h) {
        if (block.timestamp > a.validUntil) revert GE_Expired();
        address curAtm = vault.atm();
        _checkShape(a, curAtm);
        uint64 last = lastSeq[a.shard];
        if (a.seq <= last) revert GE_SeqNotIncreasing();
        if (a.seq != last + 1 && block.timestamp <= a.prevValidUntil) revert GE_SeqGap();
        h = actionHash(a);
        (uint8 status, uint16 cShard, uint8 role, uint256 n) = authority.checkQuorum(curAtm, h, cosign);
        if (status == 1 || (status == 0 && role != ROLE_EFFECTIVE)) revert GE_CommitteeNotAcceptable();
        if (status != 0 || n < THRESHOLD) revert GE_ThresholdNotMet();
        if (cShard != a.shard) revert GE_ShardMismatch();
        lastSeq[a.shard] = a.seq;
        if (a.kind == KIND_PAUSE) {
            eta[h] = block.timestamp;
            executed[h] = true;
            emit ActionQueued(h, a.shard, a.seq, a.kind, a.target, a.arg, block.timestamp);
            vault.pause();
            emit ActionExecuted(h, a.kind);
            return h;
        }
        uint256 e = block.timestamp + TIMELOCK;
        eta[h] = e;
        emit ActionQueued(h, a.shard, a.seq, a.kind, a.target, a.arg, e);
    }

    /// @notice Execute a queued action once its timelock has elapsed (anyone; within EXPIRY). A revert
    ///         of the target reverts this call; it may be retried in the window.
    function execute(Action calldata a) external {
        bytes32 h = actionHash(a);
        uint256 e = eta[h];
        if (e == 0) revert GE_NotQueued();
        if (executed[h]) revert GE_AlreadyExecuted();
        if (block.timestamp < e) revert GE_TimelockNotExpired();
        if (block.timestamp > e + EXPIRY) revert GE_ExecutionWindowPassed();
        address curAtm = vault.atm();
        _checkShape(a, curAtm);
        executed[h] = true;
        uint8 k = a.kind;
        if (k == KIND_UNPAUSE) {
            (,, uint256 shortfall) = vault.solvency();
            if (shortfall > uint256(a.arg)) revert GE_ShortfallExceedsAck();
            vault.unpause();
        } else if (k == KIND_PROPOSE_ATM) {
            address newAtm = address(uint160(uint256(a.arg)));
            if (newAtm.codehash != a.codeHash) revert GE_AtmCodeMismatch();
            // H-1 (audit 2026-11-11): the vault runs its structural scan once and returns the config
            // hash it pinned; a mismatch with the DAO-signed value reverts this whole call, including
            // the vault's proposal write (a separate `atmConfigHash` pre-check scanned everything twice
            // and pushed the transaction over the EIP-7825 2^24 gas cap).
            if (vault.proposeAtm(newAtm) != a.configHash) revert GE_AtmCodeMismatch();
        } else if (k == KIND_UNFREEZE) {
            IGovAtm(curAtm).unfreeze(uint16(uint256(a.arg)));
        } else {
            IGovAtm(curAtm).unhalt(); // KIND_UNHALT (PAUSE never queues; shape checked)
        }
        emit ActionExecuted(h, k);
    }

    /// @dev Kind / target / arg / nonce shape (G10-M1 nonce re-read live at queue and at execution).
    function _checkShape(Action calldata a, address curAtm) private view {
        uint8 k = a.kind;
        uint256 arg = uint256(a.arg);
        if (a.shard > MAX_SHARD_ID) revert GE_BadArg();
        bool hashes = a.codeHash != bytes32(0) || a.configHash != bytes32(0);
        if (k == KIND_PROPOSE_ATM) {
            if (a.target != address(vault)) revert GE_BadTarget();
            if (arg >> 160 != 0 || arg == 0 || a.nonce != 0 || a.codeHash == bytes32(0) || a.configHash == bytes32(0)) {
                revert GE_BadArg();
            }
            return;
        }
        if (hashes) revert GE_BadArg();
        if (k == KIND_PAUSE || k == KIND_UNPAUSE) {
            if (a.target != address(vault)) revert GE_BadTarget();
            if (k == KIND_PAUSE) {
                if (arg != 0 || a.nonce != 0) revert GE_BadArg();
            } else if (a.nonce != vault.stopNonce()) {
                revert GE_StaleStop();
            }
        } else if (k == KIND_UNFREEZE || k == KIND_UNHALT) {
            if (a.target != curAtm || curAtm == address(0)) revert GE_BadTarget();
            if (k == KIND_UNFREEZE ? arg > MAX_SHARD_ID : arg != 0) revert GE_BadArg();
            uint256 cur = k == KIND_UNFREEZE ? IGovAtm(curAtm).freezeNonce(uint16(arg)) : IGovAtm(curAtm).haltNonce();
            if (a.nonce != cur) revert GE_StaleStop();
        } else {
            revert GE_BadKind();
        }
    }
}
