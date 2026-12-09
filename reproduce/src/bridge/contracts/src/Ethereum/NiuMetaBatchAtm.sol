// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {ISP1Verifier} from "../verifiers/ISP1Verifier.sol";
import {IRiscZeroVerifier} from "../verifiers/IRiscZeroVerifier.sol";
import {IL1VaultPayout} from "./IL1VaultPayout.sol";
import {IL1PauseAuthority} from "./IL1PauseAuthority.sol";
import {NiuMetaBatchAtmPv} from "./NiuMetaBatchAtmPv.sol";

/// @title NiuMetaAnchorCodec — packing of the atm's per-shard anchor preimage (5 words)
/// @notice Inlined into the atm (internal functions, no DELEGATECALL). Watchtowers / provers use the
///         same layout (see the atm header); tests expose it through a harness.
library NiuMetaAnchorCodec {
    uint256 internal constant A_EFF_TIME = 48;
    uint256 internal constant A_PEND_EPOCH = 88;
    uint256 internal constant A_PEND_TIME = 136;
    uint256 internal constant A_PEND_READY = 176;
    uint256 internal constant A_SEQ = 216;
    uint256 internal constant P_TIME = 48;
    uint256 internal constant P_SEQ = 88;
    uint256 internal constant P_EFF_SEQ = 128;
    uint256 internal constant M48 = (uint256(1) << 48) - 1;
    uint256 internal constant M40 = (uint256(1) << 40) - 1;

    /// @notice Pack an anchor view into the stored 5-word preimage (reverts on out-of-range fields).
    function packAnchor(NiuMetaBatchAtm.AnchorView memory v) internal pure returns (NiuMetaBatchAtm.AnchorState memory s) {
        if (
            v.effEpoch > M48 || v.pendEpoch > M48 || v.effTime > M40 || v.pendTime > M40 || v.pendReadyAt > M40
                || v.seq > M40 || v.prevEpoch > M48 || v.prevTime > M40 || v.prevSeq > M40 || v.effSeq > M40
        ) revert NiuMetaBatchAtm.BA_BadEndpoint();
        s.effCommit = v.effCommit;
        s.pendCommit = v.pendCommit;
        s.meta = uint256(v.effEpoch) | (uint256(v.effTime) << A_EFF_TIME) | (uint256(v.pendEpoch) << A_PEND_EPOCH)
            | (uint256(v.pendTime) << A_PEND_TIME) | (uint256(v.pendReadyAt) << A_PEND_READY)
            | (uint256(v.seq) << A_SEQ);
        s.prevCommit = v.prevCommit;
        s.prevMeta = uint256(v.prevEpoch) | (uint256(v.prevTime) << P_TIME) | (uint256(v.prevSeq) << P_SEQ)
            | (uint256(v.effSeq) << P_EFF_SEQ);
    }

    function unpackAnchor(NiuMetaBatchAtm.AnchorState memory s) internal pure returns (NiuMetaBatchAtm.AnchorView memory v) {
        uint256 m = s.meta;
        v.effCommit = s.effCommit;
        v.effEpoch = uint64(m & M48);
        v.effTime = uint64((m >> A_EFF_TIME) & M40);
        v.pendCommit = s.pendCommit;
        v.pendEpoch = uint64((m >> A_PEND_EPOCH) & M48);
        v.pendTime = uint64((m >> A_PEND_TIME) & M40);
        v.pendReadyAt = uint64((m >> A_PEND_READY) & M40);
        v.seq = uint64(m >> A_SEQ);
        uint256 pm = s.prevMeta;
        v.prevCommit = s.prevCommit;
        v.prevEpoch = uint64(pm & M48);
        v.prevTime = uint64((pm >> P_TIME) & M40);
        v.prevSeq = uint64((pm >> P_SEQ) & M40);
        v.effSeq = uint64((pm >> P_EFF_SEQ) & M40);
    }

}

/// @title NiuMetaBatchAtm — Ethereum-mainnet batch withdrawal terminal (P1 prototype, NOT audited)
///
/// @notice Two proofs per batch (D-26): an SP1 PLONK proof AND a RISC Zero Groth16 seal over the
///         SAME public-values bytes; both must verify (logical AND, no single-proof path, no
///         threshold, no sub-cap). The WithdrawalBatch guest (two independent implementations) verifies the NiuMeta committee
///         hand-off chain from the on-chain **effective anchor** to the batch epoch (lazy rotation,
///         D-9) plus the 99/129-signed `burn_egress_root` inclusion of every leaf, and outputs a
///         keccak Merkle root over the batch leaves. Users / keepers then `claim` per leaf.
///         Public values v3 (layout SSoT: `docs/交接班/节点/bridge-eth-p3/P3-A-出金批与保活guest.md` §10).
///
/// @dev Trust model
///      - No proxy, no owner, no parameter setter. Every parameter is `immutable`.
///      - Withdrawal / anchor-update authority = SP1 proof AND RISC Zero proof (D-26), both over the
///        same public values. SP1: immutable verifier + two immutable vkeys (batch / keep-alive, E-2).
///        RISC Zero: immutable verifier + two immutable image ids (batch / keep-alive), journal digest
///        = sha256(publicValues) computed HERE from the one pv buffer (the caller cannot supply a
///        separate journal). No setter / upgrade path for any verifier, vkey or image id; the RISC
///        Zero address must be a pinned `RiscZeroGroth16Verifier`, never the upgradeable router. `msg.sender` never authorizes coin
///        movement; `feeRecipient` (proof-bound) only gets a time-boxed claim priority.
///      - Guard (stop-only): `guardAuthority` (NiuMetaPauseAuthority: ≥ 44/129 BLS co-signature of an
///        acceptable committee of a shard of THIS atm; anyone submits, self-paid, no reimbursement —
///        C-16). Acceptable = the shard's EFFECTIVE anchor committee, or (G-4 / U-2) its PREVIOUS
///        effective committee while that committee is still within the anchor-age fence. Who may do what
///        (G-16 / U-8): FREEZE — any acceptable committee of any shard; VOID_PENDING / VOID_BATCH — only
///        an acceptable committee of the TARGET shard; ROLLBACK_EFFECTIVE — only the PREVIOUS committee
///        of the target shard. Every action also freezes the target shard. There is NO governance guard
///        path (vault `pause()` is the governance stop). No guard path moves funds.
///      - Automatic halt (R2-b): a verified batch / keep-alive whose NiuMeta status leaf has `halt = 1`
///        stops every claim of this atm without any co-signature. Halt evidence is only effective if its
///        `status_time` is newer (NiuMeta time) than the last governance `unhalt` (replay of old evidence cannot
///        re-halt). Sealed-total guard (R2-a): per shard, gross paid ≤ max proven NiuMeta sealed total.
///      - Privileged surface after construction (user principle 2026-11-09): `unfreeze` and `unhalt`
///        (governance) — without them a threshold freeze / an automatic halt would be permanent. Deployer
///        has none. No proxy, no `delegatecall` (the vault scans for it before installing an atm, C-11).
///      - Revocation of an EFFECTIVE anchor (C-6): there is no revocation set. A forged effective
///        anchor is handled by freezing / ROLLBACK by the previous committee (G-4) and D-19 replacement.
///      - Funds live in the vault; this contract calls `payout(withdrawalId, to, net, feeTo, fee, shard,
///        sealedCap)` once per single claim, and `payoutMany(ids, tos, nets, msg.sender, Σfee, shard,
///        sealedCap)` once per `claimMany` (D-22); `shard` / `sealedCap` feed the vault's per-shard
///        sealed-total check (R2-a).
///      - Leaf expiry (G-1 / U-5): a leaf can only be claimed while `block.timestamp ≤ claimNotAfter`
///        (NiuMeta seal time + 30 d). After that NiuMeta refunds it with a storage proof of the vault's
///        global nullifier slot (`NiuMetaL1Vault` slot 8, `withdrawalPaid[id] == false`) at any finalized
///        Ethereum block whose timestamp is > claimNotAfter. Any replacement atm (D-19) MUST enforce the
///        same expiry rule, otherwise the refund proof is unsound.
///
/// @dev Anchor (1 storage slot per shard): `anchorHash[shard] = keccak256(abi.encode(AnchorState))`.
///      The preimage is supplied in calldata by the caller (re-emitted in `AnchorUpdated` on every
///      change) and checked against the slot. It holds the effective anchor (proof base), at most
///      one pending anchor, and the PREVIOUS effective anchor (G-4). A pending anchor becomes effective
///      purely by time (`pendReadyAt`), and is materialised lazily by the next submit / keep-alive.
///      Packed preimage (5 words): `(effCommit, pendCommit, meta, prevCommit, prevMeta)`;
///      `meta` = effEpoch[0,48) · effTime[48,88) · pendEpoch[88,136) · pendTime[136,176) ·
///      pendReadyAt[176,216) · seq[216,256); `prevMeta` = prevEpoch[0,48) · prevTime[48,88) ·
///      prevSeq[88,128) · effSeq[128,168) (effSeq / prevSeq = the pending id under which that anchor
///      was created; 0 for a genesis anchor). `unpackAnchor` / `packAnchor` convert.
///      An uninitialised shard (hash 0) gets its first anchor ONLY through `activateShard` (C-5):
///      a dual proof by an existing shard's committee; it starts as a pending anchor.
///
/// @dev Concurrency rules (design §11.5 condition 2: "while pending, the old anchor stays the base")
///      Every proof MUST have `prev_anchor == effective anchor` (after lazy promotion of a matured
///      pending). Then, with the new commitment `N` computed from the proof's endpoint:
///        (a) N == effective           ⇒ no anchor change (batch from the current committee epoch);
///        (b) no pending, N != eff     ⇒ N becomes pending, readyAt = now + delay(age) (D-13, base
///                                       `anchorDelay` ≥ 6 h, G-3′ / U-1; batches stay `claimDelay`);
///        (c) pending P unmatured, N == P ⇒ batch "joins" P (same endpoint), claims wait for P;
///        (d) pending P unmatured, N != P ⇒ revert `PendingAnchorConflict` (retry after P matures).
///      Every batch records the transition it depends on in `BatchMeta.pendSeq`: the pending id in
///      cases (b)/(c), the effective anchor's own `effSeq` in case (a). Voiding / rolling back that
///      transition makes the batch unclaimable.
///
/// @dev Code size (EIP-170): derived views (anchorCommitOf, leafHashOf, batchKey, batchMetaHash, cap curves,
///      D-13 delay, spent counters, isClaimed, guardIntentBodyHash) are internal here and mirrored for
///      watchtowers / provers / tests by the stateless `NiuMetaBatchAtmLens` (non-normative mirror of this
///      contract's internal functions).
///      Code-size split (2026-11-09): all STATELESS checks — public-values decoding / validation of the
///      batch, keep-alive and activation layouts, the stateless leaf checks + Merkle opening of claims /
///      seals, and guard-intent window checks + body hash — live in `NiuMetaBatchAtmPv` (`pvCodec`),
///      created by this constructor and reached only by view calls (STATICCALL; no DELEGATECALL). It
///      reverts with this contract's own custom errors (same selectors). The vault scans it like a
///      verifier and pins its code hash (C-11). Every check is unchanged; only error precedence between
///      a stateless and a stateful fault in the same call can differ (stateless faults of a LATER keep-alive
///      entry / the activation endpoint now surface first in keepAlive / activateShard; claim / claimMany /
///      seal keep their order: claimMany's stateless leaf faults always reverted the whole call).
///
/// @dev ── STORAGE LAYOUT (declared order; no inheritance) ──
///      slot 0  `ledger` packed: [0,96) spentToday uint96 · [96,128) dayIndex uint32 ·
///                               [128,168) frozenMask uint40 (bit s ⇒ shard s frozen, s ≤ 39) ·
///                               [168,232) spentThisHour uint64 · [232,240) hourOfDay uint8 (0..23) ·
///                               [240] halted (R2-b)
///              Day / hour windows are fixed, aligned to `deployedAt` (not sliding).
///      slot 1  `anchorHash`       mapping(uint16 shard => bytes32)        (0 ⇒ shard not initialised)
///      slot 2  `batchCommit`      mapping(uint256 batchKey => bytes32)    (0 ⇒ unknown, VOIDED ⇒ voided)
///      slot 3  `claimedBitmap`    mapping(uint256 batchKey => mapping(uint256 word => uint256))
///              element slot = keccak256(abi.encode(word, keccak256(abi.encode(batchKey, uint256(3)))))
///      slot 4  `voidedTransition` mapping(uint256 key => bool): key = transitionKey (< 2^80) of a voided
///              pending / rolled-back transition, OR uint256(anchor commitment) of a voided / rolled-back
///              anchor (a keccak value; collision with a < 2^80 transitionKey is infeasible), so the same
///              proof cannot recreate it after a governance unfreeze
///      slot 5  `alertConsumed`    mapping(bytes32 alertId => bool)
///      slot 6  `shardSealed`      mapping(uint16 shard => uint256) max proven NiuMeta sealed total (R2-a);
///              gross paid per shard lives in the VAULT (`paidByShard`, survives atm replacement)
///      slot 7  `lastUnhaltAt`     uint64 (ETH unix seconds of the last governance unhalt; 0 = never)
///      slot 8  `voidedBatchMeta`  mapping(uint256 batchKey => bytes32 batchMetaHash) of voided batches (R-M3)
///      slot 9  `voidUnsealed`     mapping(uint16 shard => uint256) voided leaves not yet sealed into the
///              vault's permanent void set; `unfreeze(shard)` requires 0 (R-M3)
///      slot 10 `voidExpiry`       mapping(uint16 shard => uint256) N-M1: max over the shard's voided batches
///              of `statusTime + CLAIM_WINDOW + MAX_STATUS_SKEW`; after it every voided leaf is past its
///              claimNotAfter (guest: claim_not_after ≤ status_time + 30 d, leaf content fixed by NiuMeta,
///              a re-proof cannot extend it) ⇒ never claimable on any atm enforcing G-1 ⇒ sealing optional
///      slot 11 `batchUnsealed`    mapping(uint256 batchKey => uint256) F5-M1: this voided batch's own
///              contribution to `voidUnsealed[shard]`; sealing only ever subtracts from its own batch, and an
///              expired batch is dropped as a whole (its leaves are dead everywhere)
///      slot 12 `freezeNonce`      mapping(uint16 shard => uint256) G10-M1: +1 on every guard action (each
///              freezes its shard); a governance UNFREEZE names the nonce of the freeze it lifts
///      slot 13 `haltNonce`        uint256 G10-M1: +1 on every not-halted → halted transition; a governance
///              UNHALT names the nonce of the halt it lifts
///      batchKey = transitionKey layout = (uint256(shard) << 64) | seq
contract NiuMetaBatchAtm {
    // ─────────────────────────────────────────────────────────────────────────
    // Constants
    // ─────────────────────────────────────────────────────────────────────────

    /// @notice pv[0] tag of a WithdrawalBatch proof (v3, P3-A §10.3).
    bytes32 internal constant BATCH_PV_TAG = keccak256("NiuMeta_EthWithdrawBatch_v3");
    /// @notice pv[0] tag of an anchor keep-alive proof (v3, P3-A §10.4).
    bytes32 internal constant KEEPALIVE_PV_TAG = keccak256("NiuMeta_EthAnchorKeepAlive_v3");
    /// @notice pv[0] tag of a shard-activation proof (v2, P3-A §10.5), verified under the keep-alive guest.
    bytes32 internal constant ACTIVATE_PV_TAG = keccak256("NiuMeta_EthShardActivate_v2");
    /// @notice pv[1] = `PV_VERSION << 8 | mode` (P3-A §10.1).
    uint256 internal constant PV_VER_BATCH = 0x0301;
    uint256 internal constant PV_VER_KEEPALIVE = 0x0302;
    uint256 internal constant PV_VER_ACTIVATE = 0x0303;
    /// @notice Domain of the anchor commitment (v2: + pkRoot, P3-A §10.2).
    bytes32 public constant ANCHOR_COMMIT_TAG = keccak256("NiuMeta_EthWithdrawAnchor_v2");
    /// @notice Domain of a batch leaf hash (v2: + claimNotAfter, P3-A §10.6).
    bytes32 internal constant LEAF_TAG = keccak256("NiuMeta_EthWithdrawLeaf_v2");
    bytes32 internal constant BATCH_META_TAG = keccak256("NiuMeta_EthWithdrawBatchMeta_v1");
    /// @notice v3: roles (G-4 / G-16) and ROLLBACK_EFFECTIVE.
    bytes32 public constant GUARD_INTENT_DOMAIN = keccak256("NiuMeta_L1BatchAtmGuardIntent_v3");
    /// @notice P3-A §10.8 leaf-policy digest domain.
    bytes32 internal constant POLICY_TAG = keccak256("NiuMeta_EthLeafPolicy_v1");
    /// @notice G-1 / U-5: claim window bound into the policy digest (guest: claim_not_after ≤ status_time + this).
    uint64 internal constant CLAIM_WINDOW = 30 days;
    /// @dev Sentinel stored in `batchCommit` for a voided batch (keeps duplicate protection).
    bytes32 internal constant VOIDED = keccak256("NiuMeta_EthWithdrawBatch_VOIDED");

    /// @notice Batch public values v3: 23 static words (see `_decodeBatchPv`).
    uint256 internal constant BATCH_PV_LEN = 23 * 32;
    /// @notice Keep-alive public values v3: 6 header words + 12 words per shard entry (P3-A §10.4
    ///         revision 52a95c3b7: +10 status_time, +11 committee_unchanged).
    uint256 internal constant KA_HEADER_WORDS = 6;
    uint256 internal constant KA_ENTRY_WORDS = 12;
    /// @notice Activation public values v2: 14 static words (see `activateShard`).
    uint256 internal constant ACTIVATE_PV_LEN = 14 * 32;

    /// @notice Shard id range (mirrors NiuMetaWithdrawalVerifier.MAX_SHARD_ID); fits `frozenMask`.
    uint16 internal constant MAX_SHARD_ID = 39;
    /// @notice Max leaves per batch (bitmap = 16 words).
    uint32 internal constant MAX_LEAVES = 4096;

    /// @notice Expert exit unbonding (NiuMetaWithdrawalVerifier.EXPERT_EXIT_UNBONDING_BLOCKS_IMMUTABLE
    ///         = 201_600 blocks) at the 6 s turbulence slot ⇒ 14 days. Long-range fence (§11.1).
    uint256 internal constant EXPERT_EXIT_UNBONDING_BLOCKS = 201_600;
    uint256 internal constant NIUMETA_BLOCK_SECONDS = 6;
    uint256 public constant UNBONDING_SECONDS = EXPERT_EXIT_UNBONDING_BLOCKS * NIUMETA_BLOCK_SECONDS;
    /// @notice §11.5 condition 1: keep-alive period. Anchor older than this ⇒ D-13 delay growth.
    uint256 public constant KEEPALIVE_PERIOD = 24 hours;
    /// @notice G-3′ / U-1: floor of the pending-anchor delay (decoupled from the 1 h batch delay).
    uint256 internal constant MIN_ANCHOR_DELAY = 6 hours;
    /// @notice Guard intent validity span (mirrors vault / BridgeLight 1200 s).
    uint64 internal constant MAX_GUARD_INTENT_SPAN_SEC = 1200;
    /// @notice R-L3 residual (5th batch): the previous committee keeps stop / rollback rights this long
    ///         beyond the horizon (≥ 1 h after its successor matured, even in the D-13 extreme region).
    ///         Stays inside the unbonding window (margin ≥ 1 d > 1 h); it does not delay any hand-off
    ///         (stop rights never gate submit / keep-alive), it only lengthens the rollback window.
    uint256 internal constant PREV_GRACE = 1 hours;
    /// @notice R-L2: NiuMeta status time may lead Ethereum time by at most this much.
    uint256 internal constant MAX_STATUS_SKEW = 15 minutes;
    /// @notice D-20: upper bound of the proof-bound fee recipient's priority window (default = 1 h).
    uint256 internal constant MAX_PRIORITY_WINDOW = 1 hours;

    // packed AnchorState.meta layout (C-15)
    uint256 internal constant A_EFF_TIME = 48;
    uint256 internal constant A_PEND_EPOCH = 88;
    uint256 internal constant A_PEND_TIME = 136;
    uint256 internal constant A_PEND_READY = 176;
    uint256 internal constant A_SEQ = 216;
    // packed AnchorState.prevMeta layout (G-4)
    uint256 internal constant P_TIME = 48;
    uint256 internal constant P_SEQ = 88;
    uint256 internal constant P_EFF_SEQ = 128;
    uint256 internal constant M48 = (uint256(1) << 48) - 1;
    uint256 internal constant M40 = (uint256(1) << 40) - 1;
    uint256 internal constant M128 = (uint256(1) << 128) - 1;

    // ledger bit layout (slot 0)
    uint256 internal constant L_DAY_SHIFT = 96;
    uint256 internal constant L_FROZEN_SHIFT = 128;
    uint256 internal constant L_HSPENT_SHIFT = 168;
    uint256 internal constant L_HOUR_SHIFT = 232;
    uint256 internal constant L_HALT_BIT = uint256(1) << 240;
    uint256 internal constant L_DSPENT_MASK = (uint256(1) << 96) - 1;
    uint256 internal constant L_FROZEN_MASK = ((uint256(1) << 40) - 1) << 128;
    uint256 internal constant L_HSPENT_MASK = ((uint256(1) << 64) - 1) << 168;
    uint256 internal constant L_HOUR_MASK = uint256(0xff) << 232;
    /// @dev Bits that survive a day roll: frozen mask + halt.
    uint256 internal constant L_KEEP_MASK = L_FROZEN_MASK | L_HALT_BIT;

    uint8 internal constant GUARD_FREEZE = 1;
    uint8 internal constant GUARD_VOID_PENDING = 2;
    uint8 internal constant GUARD_VOID_BATCH = 3;
    /// @notice G-4: previous committee reverts the effective anchor to itself (stop-only).
    uint8 internal constant GUARD_ROLLBACK = 4;

    /// @notice Committee roles reported by `committeeRole` (and the pause authority).
    uint8 internal constant ROLE_NONE = 0;
    uint8 internal constant ROLE_EFFECTIVE = 1;
    uint8 internal constant ROLE_PREVIOUS = 2;

    // ─────────────────────────────────────────────────────────────────────────
    // Immutables
    // ─────────────────────────────────────────────────────────────────────────

    ISP1Verifier public immutable sp1Verifier;
    /// @dev D-26 second proof system. Immutable pinned `RiscZeroGroth16Verifier` (NOT the router).
    IRiscZeroVerifier public immutable riscZeroVerifier;
    /// @dev RISC Zero image id of the independently implemented withdrawal-batch guest (D-26 / E-2).
    bytes32 public immutable batchImageId;
    /// @dev RISC Zero image id of the independently implemented keep-alive guest (D-26 / E-2).
    bytes32 public immutable keepAliveImageId;
    /// @dev vkey of the withdrawal-batch guest (circuit 0xE1); used by `submitBatch` only (E-2).
    bytes32 public immutable batchProgramVKey;
    /// @dev vkey of the keep-alive guest (circuit 0xE2); used by `keepAlive` only (E-2).
    bytes32 public immutable keepAliveProgramVKey;
    uint256 public immutable chainId;
    /// @dev `keccak256(abi.encodePacked("NiuMeta", genesis_hash))`, genesis_hash = the 32-byte NiuMeta
    ///      genesis hash (E-4). The contract does not recompute it; the deployer passes the 32-byte value.
    bytes32 public immutable networkId;
    IL1VaultPayout public immutable vault;
    IL1PauseAuthority public immutable guardAuthority;
    address public immutable governance;

    /// @notice Base claim delay of a batch built on the effective anchor (§11.5 condition 2). ≥ 1 h.
    uint256 public immutable claimDelay;
    /// @notice G-3′ / U-1: base pending-anchor delay (≥ 6 h, ≥ claimDelay). A batch that creates or
    ///         joins a pending anchor waits for the anchor.
    uint256 public immutable anchorDelay;
    // largeClaimDelay (T+1, ≥ 1 day), largeThreshold and minWithdrawal (D-21) are enforced by `pvCodec`, which holds
    // them as its own public immutables (`pvCodec().largeClaimDelay()` etc.; code-size split ABI move)
    /// @notice D-13 slope: extra delay = (age − KEEPALIVE_PERIOD) × slopeBps / 10_000. ≥ 10_000.
    uint256 public immutable d13SlopeBps;
    /// @notice Safety margin below the unbonding period: pending maturity ≤ UNBONDING − margin.
    uint256 public immutable unbondingSafetyMargin;
    /// @notice Anchor age beyond which no proof may build on it (long-range fence). Also the age
    ///         beyond which a committee (effective or previous) can no longer co-sign stop actions.
    uint256 public immutable maxAnchorAge;
    /// @notice Proof-bound fee recipient's exclusive claim window after each leaf's readyAt
    ///         (D-20: ≤ MAX_PRIORITY_WINDOW = 1 h; after it anyone may claim).
    uint256 public immutable priorityWindow;
    /// @notice Daily outflow cap curve: min(initial + step × day, final), day since deployment.
    uint256 public immutable dailyCapInitial;
    uint256 public immutable dailyCapStep;
    uint256 public immutable dailyCapFinal;
    /// @notice D-21 hourly outflow cap curve, same shape and same `day` argument as the daily cap:
    ///         min(initial + step × day, final). Enforced ≤ the daily curve pointwise.
    uint256 public immutable hourlyCapInitial;
    uint256 public immutable hourlyCapStep;
    uint256 public immutable hourlyCapFinal;
    /// @notice C-7 TVL-ratio daily cap: the effective daily cap is
    ///         min(dailyCapOf(day), (vault.outstanding() + spentToday) × tvlCapBps / 10_000).
    uint256 public immutable tvlCapBps;
    uint256 public immutable deployedAt;
    /// @notice P3-A §10.8 / G-7: digest of the leaf policy the guest enforces per leaf
    ///         (`min ≤ amount ≤ hourlyCapOf(d − 1)`, `claim_not_after ≤ status_time + CLAIM_WINDOW`);
    ///         every batch pv must carry exactly this value.
    bytes32 public immutable policyDigest;
    /// @notice R-L1: keccak256(abi.encode(genesisShards, genesisEnds)) — pinned by the vault (C-11).
    bytes32 public immutable genesisAnchorsDigest;
    /// @notice Stateless public-values decoder created by this constructor (view calls only; its code hash
    ///         is pinned by the vault config hash, C-11 / code-size split 2026-11-09).
    NiuMetaBatchAtmPv public immutable pvCodec;

    // ─────────────────────────────────────────────────────────────────────────
    // Storage (ORDER IS NORMATIVE)
    // ─────────────────────────────────────────────────────────────────────────

    uint256 public ledger; // slot 0 (views: NiuMetaBatchAtmLens)
    mapping(uint16 => bytes32) public anchorHash; // slot 1
    mapping(uint256 => bytes32) public batchCommit; // slot 2
    mapping(uint256 => mapping(uint256 => uint256)) public claimedBitmap; // slot 3
    mapping(uint256 => bool) public voidedTransition; // slot 4
    mapping(bytes32 => bool) public alertConsumed; // slot 5
    mapping(uint16 => uint256) public shardSealed; // slot 6 (R2-a: max proven sealed total)
    uint64 public lastUnhaltAt; // slot 7 (R2-b)
    mapping(uint256 => bytes32) public voidedBatchMeta; // slot 8 (R-M3: meta hash of a VOID_BATCH-ed batch)
    mapping(uint16 => uint256) public voidUnsealed; // slot 9 (R-M3: voided, not yet sealed leaves per shard)
    mapping(uint16 => uint256) public voidExpiry; // slot 10 (N-M1: latest status_time + 30 d + 15 min of voided batches)
    mapping(uint256 => uint256) public batchUnsealed; // slot 11 (F5-M1: unsealed leaves of ONE voided batch)
    mapping(uint16 => uint256) public freezeNonce; // slot 12 (G10-M1: +1 on every guard action on the shard)
    uint256 public haltNonce; // slot 13 (G10-M1: +1 on every not-halted → halted transition)

    // ─────────────────────────────────────────────────────────────────────────
    // Types
    // ─────────────────────────────────────────────────────────────────────────

    /// @notice Packed preimage of `anchorHash[shard]` (5 words). Field layout: see contract header.
    ///         Pending / previous fields are zero when none.
    struct AnchorState {
        bytes32 effCommit;
        bytes32 pendCommit;
        uint256 meta;
        bytes32 prevCommit;
        uint256 prevMeta;
    }

    /// @notice Unpacked view of `AnchorState` (internal working form; `unpackAnchor`).
    struct AnchorView {
        bytes32 effCommit;
        uint64 effEpoch; // < 2^48
        uint64 effTime; // NiuMeta epoch start time of the effective committee, clamped ≤ ETH time (< 2^40)
        bytes32 pendCommit;
        uint64 pendEpoch; // < 2^48
        uint64 pendTime; // < 2^40
        uint64 pendReadyAt; // ETH unix seconds (< 2^40)
        uint64 seq; // number of pending anchors ever created (pending id, < 2^40)
        bytes32 prevCommit; // G-4: previous effective anchor (0 ⇒ none)
        uint64 prevEpoch;
        uint64 prevTime;
        uint64 prevSeq;
        uint64 effSeq; // pending id under which the effective anchor was created (0 = genesis)
    }

    /// @notice Proof endpoint (committee epoch the hand-off chain ends at). P3-A §10.2.
    struct Endpoint {
        uint64 epoch;
        bytes32 committeeRoot; // BLAKE3 over the 129 canonical compressed keys
        bytes32 pkRoot; // keccak Merkle root (width 256) over the EIP-2537 keys (pause authority)
        uint64 startHeight;
        uint64 startTime;
    }

    /// @notice Preimage of `batchCommit[batchKey]` (re-emitted in `BatchSubmitted`).
    struct BatchMeta {
        uint16 shard;
        uint64 batchSeq;
        bytes32 leafRoot;
        uint32 leafCount;
        uint64 pendSeq; // transition the batch depends on (pending id, or the eff anchor's effSeq); 0 ⇒ genesis anchor
        address feeRecipient; // 0 ⇒ no priority window
        uint64 submittedAt;
        uint64 readyAt; // base readyAt = max(submittedAt + claimDelay, pending readyAt)
        uint64 statusTime; // NiuMeta status_time of the proof; every leaf has claimNotAfter ≤ this + CLAIM_WINDOW (N-M1)
    }

    struct Leaf {
        uint32 index;
        /// @dev NiuMeta egress id = `egress_outbox_id` = Blake3("NiuMeta_BridgeEgress_v1" ‖ intent_id ‖
        ///      ext_chain_id) (same as current Atm). Globally unique on NiuMeta, independent of the
        ///      atm address; used as the vault's global nullifier key for the net payout.
        bytes32 withdrawalId;
        address recipient;
        uint128 amount; // gross, USDC base units
        uint128 maxFee; // user-signed cap on the keeper fee
        uint64 claimNotAfter; // G-1: last ETH second the leaf may be claimed (NiuMeta seal time + 30 d)
    }

    struct GuardIntent {
        bytes32 alertId;
        uint64 validAfter;
        uint64 validBefore;
        uint8 action; // GUARD_FREEZE | GUARD_VOID_PENDING | GUARD_VOID_BATCH | GUARD_ROLLBACK
        uint16 shard;
        bytes32 target; // VOID_PENDING: pendCommit · VOID_BATCH: batchCommit · ROLLBACK: effCommit · FREEZE: 0
        uint64 targetSeq; // VOID_PENDING: pending seq · VOID_BATCH: batchSeq · ROLLBACK: effSeq · FREEZE: 0
    }

    struct BatchPv {
        uint16 shard;
        uint64 batchSeq;
        bytes32 prevAnchor;
        uint64 prevStartHeight; // C-12
        Endpoint end;
        bytes32 leafRoot;
        uint32 leafCount;
        uint256 totalAmount;
        address feeRecipient;
        uint256 sealedTotal; // R2-a
        bool halt; // R2-b
        uint64 statusTime; // NiuMeta time of the status leaf
    }

    /// @notice One decoded keep-alive pv entry (`NiuMetaBatchAtmPv.decodeKeepAlive`).
    struct KaEntry {
        uint16 shard;
        bytes32 prevAnchor;
        uint64 prevStartHeight;
        Endpoint end;
        uint256 sealedTotal;
        bool halt;
        uint64 statusTime;
        bool committeeUnchanged;
    }

    // ─────────────────────────────────────────────────────────────────────────
    // Events
    // ─────────────────────────────────────────────────────────────────────────

    event AnchorUpdated(uint16 indexed shard, AnchorState state);
    /// @notice Alarm feed for watchtowers (state itself is in `AnchorUpdated`; promotion is implied
    ///         by an `AnchorUpdated` whose effCommit changed).
    event PendingAnchorCreated(uint16 indexed shard, uint64 seq, uint64 epoch, bytes32 committeeRoot);
    event PendingAnchorVoided(uint16 indexed shard, uint64 indexed seq, bytes32 commit, bytes32 alertId);
    /// @notice G-4: the effective anchor `voidedCommit` (created as transition `voidedSeq`) was
    ///         rolled back to the previous anchor by the previous committee.
    event AnchorRolledBack(uint16 indexed shard, uint64 indexed voidedSeq, bytes32 voidedCommit, bytes32 alertId);
    event BatchSubmitted(
        uint16 indexed shard, uint64 indexed batchSeq, BatchMeta meta, uint256 totalAmount, address submitter
    );
    event BatchVoided(uint16 indexed shard, uint64 indexed batchSeq, bytes32 alertId);
    /// @notice R2-b: a verified batch carried `halt = 1`; it is recorded as voided (never claimable).
    event BatchHalted(uint16 indexed shard, uint64 indexed batchSeq);
    event Claimed(
        uint16 indexed shard,
        uint64 indexed batchSeq,
        uint32 index,
        bytes32 withdrawalId,
        address recipient,
        uint256 net,
        uint256 fee,
        address indexed caller
    );
    event ShardFrozen(uint16 indexed shard, bytes32 indexed alertId, address by);
    event ShardUnfrozen(uint16 indexed shard, address by);
    event ShardActivationProposed(uint16 indexed shard, uint16 indexed sponsorShard, uint64 epoch, bytes32 committeeRoot);
    /// @notice R2-b: all claims stopped by proven NiuMeta halt evidence of `shard` at NiuMeta time `evidenceTime`.
    event Halted(uint16 indexed shard, uint64 evidenceTime);
    event Unhalted(address by);

    // ─────────────────────────────────────────────────────────────────────────
    // Errors
    // ─────────────────────────────────────────────────────────────────────────

    error BA_BadConstructorArg();
    error BA_Reentrant();
    error BA_BadPvLength();
    error BA_BadPvTag();
    error BA_BadPvVersion();
    error BA_ChainIdMismatch();
    error BA_NetworkIdMismatch();
    error BA_AtmMismatch();
    error BA_PolicyMismatch();
    error BA_ShardOutOfRange();
    error BA_ShardNotInitialised();
    error BA_ShardFrozen();
    error BA_BadAnchorPreimage();
    error BA_PrevAnchorMismatch();
    error BA_AnchorTooOld();
    error BA_PendingAnchorConflict();
    error BA_EpochNotIncreasing();
    error BA_AnchorTimeRegress();
    error BA_BadEndpoint();
    error BA_DuplicateBatch();
    error BA_BadBatchFields();
    error BA_KeepAliveNoop();
    error BA_KeepAliveShardOrder();
    error BA_UnknownBatch();
    error BA_TransitionVoided();
    error BA_IndexOutOfRange();
    error BA_BadPathLength();
    error BA_BadMerklePath();
    error BA_NotReady();
    error BA_PriorityWindow();
    error BA_FeeExceedsMax();
    error BA_AlreadyClaimed();
    error BA_DailyCapExceeded();
    error BA_HourlyCapExceeded();
    error BA_BelowMinimum();
    error BA_MaxFeeNotBelowAmount();
    error BA_BadRecipient();
    error BA_LengthMismatch();
    error BA_NotGovernance();
    error BA_HandoffSpanTooLong();
    error BA_TvlCapExceeded();
    error BA_ShardAlreadyInitialised();
    error BA_SelfSponsor();
    error BA_ZeroAlertId();
    error BA_AlertConsumed();
    error BA_IntentWindowInvalid();
    error BA_IntentOutsideWindow();
    error BA_CommitteeNotAcceptable();
    error BA_ThresholdNotMet();
    error BA_BadGuardAction();
    error BA_NoPending();
    error BA_GuardTargetMismatch();
    error BA_NotFrozen();
    error BA_GuardRoleNotAllowed();
    error BA_NoPrevious();
    error BA_Halted();
    error BA_NotHalted();
    error BA_LeafExpired();
    error BA_SealedTotalExceeded();
    error BA_StatusFromFuture();
    error BA_VoidNotSealed();
    error BA_NotVoided();

    // ─────────────────────────────────────────────────────────────────────────
    // Modifiers
    // ─────────────────────────────────────────────────────────────────────────

    /// @dev EIP-1153 transient reentrancy lock (cancun). Transient slot 0 is used only here.
    modifier nonReentrant() {
        bool locked;
        assembly ("memory-safe") {
            locked := tload(0)
        }
        if (locked) revert BA_Reentrant();
        assembly ("memory-safe") {
            tstore(0, 1)
        }
        _;
        assembly ("memory-safe") {
            tstore(0, 0)
        }
    }

    modifier onlyGovernance() {
        if (msg.sender != governance) revert BA_NotGovernance();
        _;
    }

    // ─────────────────────────────────────────────────────────────────────────
    // Constructor
    // ─────────────────────────────────────────────────────────────────────────

    struct Params {
        address sp1Verifier;
        bytes32 batchProgramVKey;
        bytes32 keepAliveProgramVKey;
        address riscZeroVerifier; // D-26: pinned RiscZeroGroth16Verifier (immutable, not the router)
        bytes32 batchImageId; // D-26: RISC Zero withdrawal-batch guest image id
        bytes32 keepAliveImageId; // D-26: RISC Zero keep-alive guest image id
        uint256 chainId; // MUST equal block.chainid (mainnet = 1)
        bytes32 networkId; // keccak256(abi.encodePacked("NiuMeta", genesis_hash)), bound in every proof (E-4)
        address vault;
        address guardAuthority;
        address governance;
        uint256 claimDelay;
        uint256 anchorDelay; // G-3′ / U-1: ≥ 6 h
        uint256 largeClaimDelay;
        uint256 largeThreshold;
        uint256 d13SlopeBps;
        uint256 unbondingSafetyMargin;
        uint256 priorityWindow;
        uint256 dailyCapInitial;
        uint256 dailyCapStep;
        uint256 dailyCapFinal;
        uint256 hourlyCapInitial;
        uint256 hourlyCapStep;
        uint256 hourlyCapFinal;
        uint256 minWithdrawal;
        uint256 tvlCapBps; // C-7, 1..10_000
    }

    /// @param genesisShards  shards initialised at deployment (strictly increasing)
    /// @param genesisEnds    committee endpoint each genesis anchor is computed from
    constructor(Params memory p, uint16[] memory genesisShards, Endpoint[] memory genesisEnds) {
        // `vault` may not exist yet: the vault can install its FIRST atm in its own constructor (the
        // deployer predicts the vault address); the vault checks `vault() == this` before installing.
        if (
            p.sp1Verifier.code.length == 0 || p.vault == address(0) || p.guardAuthority.code.length == 0
                || p.governance.code.length == 0
        ) revert BA_BadConstructorArg();
        if (p.batchProgramVKey == bytes32(0) || p.keepAliveProgramVKey == bytes32(0) || p.networkId == bytes32(0)) {
            revert BA_BadConstructorArg();
        }
        // E-2: two distinct guests ⇒ two distinct vkeys (a batch proof must never pass keepAlive, nor vice versa)
        if (p.batchProgramVKey == p.keepAliveProgramVKey) revert BA_BadConstructorArg();
        // D-26: second verifier must exist and be a different contract from the SP1 verifier (one
        // contract answering for both systems would collapse the AND into a single trust point).
        if (p.riscZeroVerifier.code.length == 0 || p.riscZeroVerifier == p.sp1Verifier) {
            revert BA_BadConstructorArg();
        }
        if (p.batchImageId == bytes32(0) || p.keepAliveImageId == bytes32(0) || p.batchImageId == p.keepAliveImageId) {
            revert BA_BadConstructorArg();
        }
        if (p.chainId != block.chainid) revert BA_BadConstructorArg();
        // R-M2: no EIP-7702 delegated EOA as governance / verifier / guard authority
        if (
            _isDelegated(p.governance) || _isDelegated(p.sp1Verifier) || _isDelegated(p.riscZeroVerifier)
                || _isDelegated(p.guardAuthority)
        ) revert BA_BadConstructorArg();
        // Spec floors (design §11.5 / §12.7): never weaker than 1 h / T+1; G-3′: anchor delay ≥ 6 h.
        if (p.claimDelay < 1 hours || p.largeClaimDelay < 1 days || p.largeClaimDelay < p.claimDelay) {
            revert BA_BadConstructorArg();
        }
        if (p.anchorDelay < MIN_ANCHOR_DELAY || p.anchorDelay < p.claimDelay) revert BA_BadConstructorArg();
        if (p.largeThreshold == 0) revert BA_BadConstructorArg();
        if (p.d13SlopeBps < 10_000 || p.d13SlopeBps > 1_000_000) revert BA_BadConstructorArg();
        if (p.unbondingSafetyMargin < 1 days || p.unbondingSafetyMargin >= UNBONDING_SECONDS) {
            revert BA_BadConstructorArg();
        }
        uint256 horizon = UNBONDING_SECONDS - p.unbondingSafetyMargin;
        if (horizon <= KEEPALIVE_PERIOD + p.anchorDelay) revert BA_BadConstructorArg();
        if (p.priorityWindow > MAX_PRIORITY_WINDOW) revert BA_BadConstructorArg();
        // Caps fit the packed ledger (day spent uint96, hour spent uint64); steps ≤ final keeps
        // `initial + step × day` far from uint256 overflow for any reachable day.
        if (
            p.dailyCapInitial == 0 || p.dailyCapFinal < p.dailyCapInitial || p.dailyCapFinal > type(uint96).max
                || p.dailyCapStep > p.dailyCapFinal
        ) revert BA_BadConstructorArg();
        if (
            p.hourlyCapInitial == 0 || p.hourlyCapFinal < p.hourlyCapInitial || p.hourlyCapFinal > type(uint64).max
                || p.hourlyCapStep > p.hourlyCapFinal
        ) revert BA_BadConstructorArg();
        // hourly(d) ≤ daily(d) for every day (pointwise on both linear parts and both ceilings)
        if (
            p.hourlyCapInitial > p.dailyCapInitial || p.hourlyCapStep > p.dailyCapStep
                || p.hourlyCapFinal > p.dailyCapFinal
        ) revert BA_BadConstructorArg();
        // a leaf of the minimum amount must be claimable from day 0
        if (p.minWithdrawal == 0 || p.minWithdrawal > p.hourlyCapInitial) revert BA_BadConstructorArg();
        if (p.tvlCapBps == 0 || p.tvlCapBps > 10_000) revert BA_BadConstructorArg();
        if (genesisShards.length == 0 || genesisShards.length != genesisEnds.length) revert BA_BadConstructorArg();

        sp1Verifier = ISP1Verifier(p.sp1Verifier);
        batchProgramVKey = p.batchProgramVKey;
        keepAliveProgramVKey = p.keepAliveProgramVKey;
        riscZeroVerifier = IRiscZeroVerifier(p.riscZeroVerifier);
        batchImageId = p.batchImageId;
        keepAliveImageId = p.keepAliveImageId;
        chainId = p.chainId;
        networkId = p.networkId;
        vault = IL1VaultPayout(p.vault);
        guardAuthority = IL1PauseAuthority(p.guardAuthority);
        governance = p.governance;
        claimDelay = p.claimDelay;
        anchorDelay = p.anchorDelay;
        d13SlopeBps = p.d13SlopeBps;
        unbondingSafetyMargin = p.unbondingSafetyMargin;
        // pending maturity (≥ anchorDelay after creation) must stay inside the horizon
        maxAnchorAge = horizon - p.anchorDelay;
        priorityWindow = p.priorityWindow;
        dailyCapInitial = p.dailyCapInitial;
        dailyCapStep = p.dailyCapStep;
        dailyCapFinal = p.dailyCapFinal;
        hourlyCapInitial = p.hourlyCapInitial;
        hourlyCapStep = p.hourlyCapStep;
        hourlyCapFinal = p.hourlyCapFinal;
        tvlCapBps = p.tvlCapBps;
        deployedAt = block.timestamp;
        policyDigest = keccak256(
            abi.encode(
                POLICY_TAG,
                uint64(block.timestamp),
                p.minWithdrawal,
                p.hourlyCapInitial,
                p.hourlyCapStep,
                p.hourlyCapFinal,
                CLAIM_WINDOW
            )
        );

        genesisAnchorsDigest = keccak256(abi.encode(genesisShards, genesisEnds));
        pvCodec = new NiuMetaBatchAtmPv(p.minWithdrawal, p.largeThreshold, p.largeClaimDelay, p.priorityWindow);
        uint256 last;
        for (uint256 i = 0; i < genesisShards.length; i++) {
            uint16 s = genesisShards[i];
            if (s > MAX_SHARD_ID || (i > 0 && s <= last)) revert BA_BadConstructorArg();
            last = s;
            Endpoint memory e = genesisEnds[i];
            if (e.committeeRoot == bytes32(0) || e.pkRoot == bytes32(0) || e.epoch > M48) {
                revert BA_BadConstructorArg();
            }
            AnchorView memory v;
            v.effCommit = anchorCommitOf(s, e);
            v.effEpoch = e.epoch;
            // M-1 (audit 2026-11-11): the genesis anchor ages from the committee's start time, clamped to
            // ETH time — the same rule `_checkNewEnd` applies to every later endpoint — so deploying with an
            // old committee can never extend that committee's age fence (members may have exited and
            // unbonded). An old endpoint only shortens this atm's life (fail-safe); deployment tooling
            // requires the current endpoint (`DeployEthL1.checkGenesisFresh`). For a D-19 replacement atm
            // the genesis set is part of the public DAO proposal.
            v.effTime = e.startTime < block.timestamp ? e.startTime : uint64(block.timestamp);
            _storeAnchor(s, v);
        }
    }

    // ─────────────────────────────────────────────────────────────────────────
    // Views
    // ─────────────────────────────────────────────────────────────────────────

    /// @notice Anchor commitment v2 of a committee endpoint (watchtowers recompute this from NiuMeta).
    function anchorCommitOf(uint16 shard, Endpoint memory e) internal view returns (bytes32) {
        return keccak256(
            abi.encode(
                ANCHOR_COMMIT_TAG, networkId, shard, e.epoch, e.committeeRoot, e.pkRoot, e.startHeight, e.startTime
            )
        );
    }


    function batchMetaHash(BatchMeta memory m) internal pure returns (bytes32) {
        return keccak256(abi.encode(BATCH_META_TAG, m));
    }

    function batchKey(uint16 shard, uint64 seq) internal pure returns (uint256) {
        return (uint256(shard) << 64) | uint256(seq);
    }

    /// @notice Role of committee endpoint `e` on `shard`, given the shard's current anchor preimage
    ///         `st` (must match the slot). Used by the pause authority for the vault pause and this
    ///         atm's guard.
    ///         Stop-rights window (R-L3): age ≤ maxAnchorAge + anchorDelay = UNBONDING − margin (the
    ///         horizon every pending matures by), so the base committee keeps VOID_PENDING over its own
    ///         pending until that pending matures, and a freshly demoted previous committee is not
    ///         born-expired. Still inside the unbonding window (members left no earlier than the start).
    ///         ROLE_EFFECTIVE: `e` is the stored effective anchor. ROLE_PREVIOUS (G-4 / U-2): `e` is the
    ///         stored previous effective anchor (age from its own start). A pending (even matured, not yet promoted) committee is never accepted;
    ///         a frozen / halted shard's committees still are (stop-only).
    function committeeRole(uint16 shard, AnchorState calldata st, Endpoint calldata e) external view returns (uint8) {
        // shard > MAX_SHARD_ID ⇒ anchorHash is 0 (anchors are only ever stored for shards ≤ 39) ⇒ ROLE_NONE
        bytes32 h = anchorHash[shard];
        if (h == bytes32(0) || keccak256(abi.encode(st)) != h) return ROLE_NONE;
        bytes32 c = anchorCommitOf(shard, e);
        if (st.effCommit != bytes32(0) && c == st.effCommit) {
            // F5-L2: while a MATURED (possibly never promoted) pending exists, the stored effective
            // committee keeps the same PREV_GRACE as a demoted previous committee
            uint256 g = st.pendCommit != bytes32(0) && block.timestamp >= ((st.meta >> A_PEND_READY) & M40)
                ? PREV_GRACE
                : 0;
            return block.timestamp - ((st.meta >> A_EFF_TIME) & M40) <= maxAnchorAge + anchorDelay + g
                ? ROLE_EFFECTIVE
                : ROLE_NONE;
        }
        if (st.prevCommit != bytes32(0) && c == st.prevCommit) {
            return block.timestamp - ((st.prevMeta >> P_TIME) & M40) <= maxAnchorAge + anchorDelay + PREV_GRACE
                ? ROLE_PREVIOUS
                : ROLE_NONE;
        }
        return ROLE_NONE;
    }

    /// @notice D-13 pending delay for an effective anchor of age `age` (reverts if too old).
    ///         Base = `anchorDelay` (G-3′), growing past KEEPALIVE_PERIOD, clamped into the horizon.
    function pendingDelayForAge(uint256 age) internal view returns (uint256 delay) {
        if (age > maxAnchorAge) revert BA_AnchorTooOld();
        delay = anchorDelay;
        if (age > KEEPALIVE_PERIOD) {
            delay += ((age - KEEPALIVE_PERIOD) * d13SlopeBps) / 10_000;
        }
        // Pending must mature while the base anchor is still ≤ UNBONDING − margin old.
        uint256 room = UNBONDING_SECONDS - unbondingSafetyMargin - age; // ≥ anchorDelay by maxAnchorAge
        if (delay > room) delay = room;
    }

    function dailyCapOf(uint256 day) internal view returns (uint256) {
        uint256 c = dailyCapInitial + dailyCapStep * day;
        return c > dailyCapFinal ? dailyCapFinal : c;
    }

    /// @notice C-7 TVL part of the daily cap, given what this atm already paid out today (gross).
    function tvlCapFor(uint256 spentTodayGross) internal view returns (uint256) {
        return ((vault.outstanding() + spentTodayGross) * tvlCapBps) / 10_000;
    }

    /// @notice Hourly cap for an hour that falls in `day` (same day index as `dailyCapOf`).
    function hourlyCapOf(uint256 day) internal view returns (uint256) {
        uint256 c = hourlyCapInitial + hourlyCapStep * day;
        return c > hourlyCapFinal ? hourlyCapFinal : c;
    }

    // G-7: per-leaf bound used by the guest = hourlyCapOf(max(d − 1, 0)), d = whole days since
    // `deployedAt` at the NiuMeta status time (P3-A §10.8; bound by `policyDigest`). The hourly curve
    // never decreases, so such a leaf is claimable on every later day.

    function currentDay() internal view returns (uint256) {
        return (block.timestamp - deployedAt) / 1 days;
    }



    function isFrozen(uint16 shard) public view returns (bool) {
        return shard <= MAX_SHARD_ID && (ledger >> (L_FROZEN_SHIFT + uint256(shard))) & 1 == 1;
    }

    /// @notice R2-b: true ⇒ every claim reverts until governance `unhalt`.
    function halted() public view returns (bool) {
        return ledger & L_HALT_BIT != 0;
    }


    // ─────────────────────────────────────────────────────────────────────────
    // Submit batch
    // ─────────────────────────────────────────────────────────────────────────

    /// @notice Submit one WithdrawalBatch (anyone; fee priority goes to the proof-bound recipient).
    ///         A batch whose status leaf says `halt = 1` is verified, its anchor / sealed-total effects
    ///         are applied, it halts the atm (if the evidence is fresh) and it is recorded as VOIDED.
    /// @param sp1Proof  SP1 PLONK proof under `batchProgramVKey`
    /// @param r0Seal    RISC Zero seal under `batchImageId`, journal == `publicValues` byte for byte
    /// @param st        current preimage of `anchorHash[shard]` (from the latest `AnchorUpdated` event)
    function submitBatch(
        bytes calldata sp1Proof,
        bytes calldata r0Seal,
        bytes calldata publicValues,
        AnchorState calldata st
    )
        external
        nonReentrant
    {
        BatchPv memory pv = pvCodec.decodeBatch(publicValues, chainId, networkId, policyDigest);
        if (pv.leafRoot == bytes32(0) || pv.leafCount == 0 || pv.leafCount > MAX_LEAVES || pv.totalAmount == 0) {
            revert BA_BadBatchFields();
        }
        uint256 key = batchKey(pv.shard, pv.batchSeq);
        if (batchCommit[key] != bytes32(0)) revert BA_DuplicateBatch();

        (AnchorView memory s, bool changed) = _loadAndPromote(pv.shard, st, false);
        if (pv.prevAnchor != s.effCommit) revert BA_PrevAnchorMismatch();
        uint256 age = block.timestamp - s.effTime;
        if (age > maxAnchorAge) revert BA_AnchorTooOld();

        bytes32 n = anchorCommitOf(pv.shard, pv.end);
        uint64 pendSeq;
        uint256 readyAt = block.timestamp + claimDelay;
        if (n == s.effCommit) {
            // (a) same committee epoch as the effective anchor: depends on the eff transition (G-4)
            pendSeq = s.effSeq;
        } else if (s.pendCommit == bytes32(0)) {
            // (b) new pending
            uint256 pr = _createPending(pv.shard, s, pv.end, n, age);
            pendSeq = s.seq;
            if (pr > readyAt) readyAt = pr;
            changed = true;
        } else if (n == s.pendCommit) {
            // (c) join the unmatured pending
            pendSeq = s.seq;
            if (s.pendReadyAt > readyAt) readyAt = s.pendReadyAt;
        } else {
            revert BA_PendingAnchorConflict(); // (d)
        }

        _checkSpan(pv.prevStartHeight, pv.end.startHeight);

        // Proof verification after all cheap checks (fail cheap on stale submissions). D-26: both.
        _verifyBoth(batchProgramVKey, batchImageId, publicValues, sp1Proof, r0Seal);

        if (changed) _storeAnchor(pv.shard, s);
        _raiseSealed(pv.shard, pv.sealedTotal);
        if (pv.halt) {
            // R2-b: the batch itself never becomes claimable (seq consumed, no replay)
            batchCommit[key] = VOIDED;
            emit BatchHalted(pv.shard, pv.batchSeq);
            _haltIfFresh(pv.shard, pv.statusTime);
            return;
        }
        BatchMeta memory m = BatchMeta({
            shard: pv.shard,
            batchSeq: pv.batchSeq,
            leafRoot: pv.leafRoot,
            leafCount: pv.leafCount,
            pendSeq: pendSeq,
            feeRecipient: pv.feeRecipient,
            submittedAt: uint64(block.timestamp),
            readyAt: uint64(readyAt),
            statusTime: pv.statusTime
        });
        batchCommit[key] = batchMetaHash(m);
        emit BatchSubmitted(pv.shard, pv.batchSeq, m, pv.totalAmount, msg.sender);
    }

    // ─────────────────────────────────────────────────────────────────────────
    // Keep-alive
    // ─────────────────────────────────────────────────────────────────────────

    /// @notice Advance anchors / report status of one or more shards without any withdrawal (anyone).
    /// @dev Entry with ≥ 1 hop (endpoint ≠ effective): creates a pending anchor (no pending may exist),
    ///      as in v2. Entry with 0 hops (endpoint == effective, P3-A §10.4 "status only"): accepted only
    ///      if it carries fresh `halt = 1` or raises the shard's sealed total; otherwise `KeepAliveNoop`.
    ///      Halt freshness uses the entry's `status_time` (+10), same rule as batches: evidence not newer
    ///      than the last governance unhalt cannot re-halt (replay protection).
    ///      Frozen shard (H-2, user ruling 2026-11-11 option B): a freeze stops claims and batch submission
    ///      only — hand-offs continue exactly as on a live shard (pending → `anchorDelay`/D-13 maturity →
    ///      lazy promotion; every pending stays voidable by VOID_PENDING), so a freeze can never age a
    ///      shard's anchors out (K-1). While frozen, a promotion keeps a previous committee that still holds
    ///      stop rights in the previous slot (ROLLBACK target pinned, see `_loadAndPromote`). An entry whose
    ///      proof says `committee_unchanged = 1` (U-7, every hop a same-root hand-off) still refreshes the
    ///      effective anchor in place without a pending.
    /// @param sts  current anchor preimages, one per pv entry, same order
    function keepAlive(
        bytes calldata sp1Proof,
        bytes calldata r0Seal,
        bytes calldata publicValues,
        AnchorState[] calldata sts
    )
        external
        nonReentrant
    {
        KaEntry[] memory es = pvCodec.decodeKeepAlive(publicValues, chainId, networkId);
        uint256 count = es.length;
        if (count != sts.length) revert BA_BadPvLength();

        AnchorView[] memory out = new AnchorView[](count);
        // per entry: bit 255 = anchor changed
        bool[] memory chg = new bool[](count);
        for (uint256 i = 0; i < count; i++) {
            KaEntry memory k = es[i];
            uint16 shard = k.shard;
            Endpoint memory e = k.end;
            bool frozen = isFrozen(shard);
            // H-2: promotion happens on a frozen shard too (rollback target pinned while frozen)
            (AnchorView memory s, bool changed) = _loadAndPromote(shard, sts[i], true);
            if (k.prevAnchor != s.effCommit) revert BA_PrevAnchorMismatch();
            uint256 age = block.timestamp - s.effTime;
            if (age > maxAnchorAge) revert BA_AnchorTooOld();
            bytes32 n = anchorCommitOf(shard, e);
            if (n == s.effCommit) {
                // 0 hops: status only
                bool useful = (k.sealedTotal > shardSealed[shard]) || (k.halt && _fresh(k.statusTime));
                if (!useful) revert BA_KeepAliveNoop();
            } else if (frozen && k.committeeUnchanged && s.pendCommit == bytes32(0)) {
                // U-7 (user ruling 2026-11-09, 3rd batch): a frozen shard may refresh its EFFECTIVE
                // committee in place when the proof attests that every hop was a same-root hand-off
                // (committee_unchanged = 1, G-5); no pending, prev slot untouched, effSeq unchanged
                // (rollback still kills its batches). Any other hand-off takes the pending path below (H-2).
                uint64 t = _checkNewEnd(s, e, n);
                // the superseded endpoint of this committee can never come back as a pending (replay
                // of its original hand-off after a rollback)
                voidedTransition[uint256(s.effCommit)] = true;
                s.effCommit = n;
                s.effEpoch = e.epoch;
                s.effTime = t;
                changed = true;
            } else {
                if (s.pendCommit != bytes32(0)) revert BA_PendingAnchorConflict();
                _createPending(shard, s, e, n, age);
                changed = true;
            }
            _checkSpan(k.prevStartHeight, e.startHeight);
            out[i] = s;
            chg[i] = changed;
        }

        _verifyBoth(keepAliveProgramVKey, keepAliveImageId, publicValues, sp1Proof, r0Seal);

        for (uint256 i = 0; i < count; i++) {
            KaEntry memory k = es[i];
            if (chg[i]) _storeAnchor(k.shard, out[i]);
            _raiseSealed(k.shard, k.sealedTotal);
            if (k.halt) _haltIfFresh(k.shard, k.statusTime);
        }
    }

    // ─────────────────────────────────────────────────────────────────────────
    // Shard activation (C-5)
    // ─────────────────────────────────────────────────────────────────────────

    /// @notice Create the FIRST anchor of a shard that has none, from a dual proof (D-26, keep-alive
    ///         guest pair, pv tag `ACTIVATE_PV_TAG`) that an EXISTING shard's committee issued it:
    ///         the guest verifies a hand-off chain of `sponsorShard` from its effective anchor
    ///         (`sponsorPrevAnchor`) and that the chain-end committee 99/129-signed NiuMeta's
    ///         committed activation of `shard` with initial committee `e` (incoming committee
    ///         canonical / PoP / root, same rules as a hand-off). There is no deployer / governance
    ///         entry for new-shard anchors. The new anchor starts as a PENDING anchor (delay from the
    ///         sponsor's age, D-13 / G-3′), so watchtowers can void it like any other transition.
    /// @dev pv v2 (14 words): 0 tag · 1 ver_mode · 2 chain_id · 3 network_id · 4 atm · 5 sponsor_shard ·
    ///      6 sponsor_prev_anchor · 7 sponsor_prev_start_height · 8 shard · 9 epoch · 10 committee_root ·
    ///      11 pk_root · 12 start_height · 13 start_time
    /// @param sponsorSt current preimage of the sponsor shard's anchor
    /// @param shardSt   current preimage of the new shard's anchor (only read if a previous
    ///                  activation was voided, i.e. the slot is non-zero but holds no anchor)
    function activateShard(
        bytes calldata sp1Proof,
        bytes calldata r0Seal,
        bytes calldata publicValues,
        AnchorState calldata sponsorSt,
        AnchorState calldata shardSt
    ) external nonReentrant {
        (uint16 sponsor, bytes32 sponsorPrev, uint16 shard, Endpoint memory e) =
            pvCodec.decodeActivate(publicValues, chainId, networkId);
        (AnchorView memory sp, bool spChanged) = _loadAndPromote(sponsor, sponsorSt, false);
        if (sponsorPrev != sp.effCommit) revert BA_PrevAnchorMismatch();
        uint256 age = block.timestamp - sp.effTime;
        if (age > maxAnchorAge) revert BA_AnchorTooOld();

        if (isFrozen(shard)) revert BA_ShardFrozen();
        AnchorView memory s;
        bytes32 h = anchorHash[shard];
        if (h != bytes32(0)) {
            if (keccak256(abi.encode(shardSt)) != h) revert BA_BadAnchorPreimage();
            s = NiuMetaAnchorCodec.unpackAnchor(shardSt);
            if (s.effCommit != bytes32(0) || s.pendCommit != bytes32(0)) revert BA_ShardAlreadyInitialised();
        }
        _createPending(shard, s, e, anchorCommitOf(shard, e), age);

        _verifyBoth(keepAliveProgramVKey, keepAliveImageId, publicValues, sp1Proof, r0Seal);

        if (spChanged) _storeAnchor(sponsor, sp);
        _storeAnchor(shard, s);
        emit ShardActivationProposed(shard, sponsor, e.epoch, e.committeeRoot);
    }

    // ─────────────────────────────────────────────────────────────────────────
    // Claims
    // ─────────────────────────────────────────────────────────────────────────

    /// @notice Claim one leaf. `fee` (≤ leaf.maxFee) is paid to `msg.sender`; net to recipient.
    ///         Every condition that `claimMany` skips on reverts here (expired, already claimed,
    ///         daily / TVL / hourly cap, sealed total); a withdrawalId already paid through another
    ///         atm reverts in the vault.
    /// @dev C-17: the vault is called with `amount = net = leaf.amount − fee` (what the recipient
    ///      receives) and `fee`; the vault accounts `net + fee = leaf.amount` (gross).
    function claim(BatchMeta calldata m, Leaf calldata leaf, uint256 fee, bytes32[] calldata path)
        external
        nonReentrant
    {
        (uint256 key, uint256 l, Caps memory c) = _claimStart(m);
        pvCodec.checkLeaf(m, leaf, fee, path, msg.sender);
        _take(key, leaf, c, true);
        _claimEnd(l, c);
        uint256 net = uint256(leaf.amount) - fee;
        // One vault call per leaf: net (> 0, since fee < amount) to recipient, fee to the caller.
        vault.payout(leaf.withdrawalId, leaf.recipient, net, msg.sender, fee, m.shard, c.sealedMax);
        emit Claimed(m.shard, m.batchSeq, leaf.index, leaf.withdrawalId, leaf.recipient, net, fee, msg.sender);
    }

    /// @notice Keeper merged claim of many leaves of ONE batch.
    /// @dev Partial-failure semantics:
    ///        SKIP  (leaf left unclaimed, no revert): already claimed in this atm (front-run race, or
    ///              the same leaf listed twice in this call), its withdrawalId already paid by the
    ///              vault through another atm (C-13, read-only `withdrawalPaid`), expired (G-1), the
    ///              leaf would exceed today's / this hour's / the TVL-ratio remaining cap (waits for the
    ///              next window), or the shard's proven sealed total (R2-a).
    ///        REVERT the whole call: anything that is the caller's fault or a batch-level stop —
    ///              unknown / voided batch, voided transition, frozen shard, halted atm, bad index /
    ///              path, not ready, priority window, fee > maxFee, leaf below minimum / maxFee ≥
    ///              amount, bad recipient, vault payoutMany failure.
    ///      All skip decisions are made BEFORE the vault call; the vault receives only the leaves to
    ///      pay, in ONE `payoutMany` (each id still its own global nullifier) with the fees merged
    ///      into one transfer to `msg.sender` (D-22). No vault call if nothing is paid.
    /// @param flatPaths  leaves.length × depth(leafCount) sibling hashes, leaf-major
    /// @return claimed number of leaves actually paid
    function claimMany(
        BatchMeta calldata m,
        Leaf[] calldata leaves,
        uint256[] calldata fees,
        bytes32[] calldata flatPaths
    ) external nonReentrant returns (uint256 claimed) {
        uint256 n = leaves.length;
        if (n != fees.length || n == 0) revert BA_LengthMismatch();
        (uint256 key, uint256 l, Caps memory c) = _claimStart(m);
        // every stateless leaf check (incl. path length / Merkle) up front: such a failure reverts the whole
        // call in the loop order anyway, so checking first changes neither the outcome nor the error
        pvCodec.checkLeaves(m, leaves, fees, flatPaths, msg.sender);
        bytes32[] memory ids = new bytes32[](n);
        address[] memory tos = new address[](n);
        uint256[] memory nets = new uint256[](n);
        for (uint256 k = 0; k < n; k++) {
            Leaf calldata leaf = leaves[k];
            uint256 fee = fees[k];
            if (!_take(key, leaf, c, false)) continue;
            uint256 net = uint256(leaf.amount) - fee; // > 0: fee ≤ maxFee < amount
            ids[claimed] = leaf.withdrawalId;
            tos[claimed] = leaf.recipient;
            nets[claimed] = net;
            c.feeSum += fee;
            claimed++;
            emit Claimed(m.shard, m.batchSeq, leaf.index, leaf.withdrawalId, leaf.recipient, net, fee, msg.sender);
        }
        _claimEnd(l, c);
        if (claimed != 0) {
            assembly ("memory-safe") {
                mstore(ids, claimed)
                mstore(tos, claimed)
                mstore(nets, claimed)
            }
            vault.payoutMany(ids, tos, nets, msg.sender, c.feeSum, m.shard, c.sealedMax);
        }
    }

    struct Caps {
        uint256 dayCap;
        uint256 tvlCap;
        uint256 hourCap;
        uint256 dSpent;
        uint256 hSpent;
        uint256 feeSum;
        uint256 sealedMax;
        uint256 paid;
    }

    function _claimStart(BatchMeta calldata m)
        private
        view
        returns (uint256 key, uint256 l, Caps memory c)
    {
        key = _checkBatch(m);
        l = _roll(ledger);
        if (l & L_HALT_BIT != 0) revert BA_Halted();
        if ((l >> (L_FROZEN_SHIFT + uint256(m.shard))) & 1 == 1) revert BA_ShardFrozen();
        uint256 day = (l >> L_DAY_SHIFT) & 0xffffffff;
        c.dSpent = l & L_DSPENT_MASK;
        c.hSpent = (l & L_HSPENT_MASK) >> L_HSPENT_SHIFT;
        c.dayCap = dailyCapOf(day);
        c.tvlCap = tvlCapFor(c.dSpent);
        c.hourCap = hourlyCapOf(day);
        c.sealedMax = shardSealed[m.shard];
        c.paid = vault.paidByShard(m.shard); // global per shard, all atms (R2-a)
    }

    function _claimEnd(uint256 l, Caps memory c) private {
        ledger = _withSpent(l, c.dSpent, c.hSpent);
    }

    /// @dev Checks one leaf and, if payable, marks it claimed and books it against the caps.
    ///      strict ⇒ every "skip" condition reverts instead (single `claim`); the vault nullifier is
    ///      only pre-checked when not strict (strict: the vault itself reverts).
    function _take(uint256 key, Leaf calldata leaf, Caps memory c, bool strict) private returns (bool) {
        uint256 err;
        uint256 wordIx = leaf.index >> 8;
        uint256 bit = 1 << (leaf.index & 255);
        uint256 w = claimedBitmap[key][wordIx];
        uint256 amt = leaf.amount;
        if (block.timestamp > leaf.claimNotAfter) err = uint256(uint32(BA_LeafExpired.selector)); // G-1
        else if (w & bit != 0) err = uint256(uint32(BA_AlreadyClaimed.selector));
        else if (!strict && vault.withdrawalBlocked(leaf.withdrawalId)) return false; // C-13 / R-M3
        else if (c.dSpent + amt > c.dayCap) err = uint256(uint32(BA_DailyCapExceeded.selector));
        else if (c.dSpent + amt > c.tvlCap) err = uint256(uint32(BA_TvlCapExceeded.selector));
        else if (c.hSpent + amt > c.hourCap) err = uint256(uint32(BA_HourlyCapExceeded.selector));
        else if (c.paid + amt > c.sealedMax) err = uint256(uint32(BA_SealedTotalExceeded.selector)); // R2-a
        if (err != 0) {
            if (!strict) return false;
            assembly ("memory-safe") {
                mstore(0, shl(224, err))
                revert(0, 4)
            }
        }
        claimedBitmap[key][wordIx] = w | bit;
        c.dSpent += amt;
        c.hSpent += amt;
        c.paid += amt;
        return true;
    }

    // ─────────────────────────────────────────────────────────────────────────
    // Guard (stop-only)
    // ─────────────────────────────────────────────────────────────────────────

    /// @notice Watchtower threshold action (anyone submits, self-paid, no reimbursement — C-16).
    ///         Every action also freezes `it.shard`. `st` is required for VOID_PENDING / ROLLBACK
    ///         (current anchor preimage of `it.shard`), `m` for VOID_BATCH (batch meta); unused otherwise.
    ///         Committee rights (G-16 / G-4): FREEZE — effective or previous committee of ANY shard;
    ///         VOID_PENDING / VOID_BATCH — effective or previous committee of `it.shard` only, except
    ///         that a shard with NO effective anchor (its activation is still pending, C-5) can have
    ///         that pending voided by any shard's committee (it has no committee of its own yet);
    ///         ROLLBACK — previous committee of `it.shard` only.
    /// @param cosign  `guardAuthority` co-signature (≥ 44/129) over `guardIntentBodyHash(it)`
    function guardWithThreshold(
        GuardIntent calldata it,
        bytes calldata cosign,
        AnchorState calldata st,
        BatchMeta calldata m
    ) external nonReentrant {
        if (it.alertId == bytes32(0)) revert BA_ZeroAlertId();
        if (alertConsumed[it.alertId]) revert BA_AlertConsumed();
        // window checks + body hash (GUARD_INTENT_DOMAIN ‖ chainid ‖ this atm ‖ intent) in the stateless codec
        (uint8 status, uint16 cShard, uint8 role,) =
            guardAuthority.checkQuorum(address(this), pvCodec.guardIntentBodyHash(it), cosign);
        if (status == 1) revert BA_CommitteeNotAcceptable();
        if (status != 0) revert BA_ThresholdNotMet();
        if (role != ROLE_EFFECTIVE && role != ROLE_PREVIOUS) revert BA_CommitteeNotAcceptable();
        if (it.action == GUARD_ROLLBACK && (role != ROLE_PREVIOUS || cShard != it.shard)) {
            revert BA_GuardRoleNotAllowed(); // G-4
        }
        alertConsumed[it.alertId] = true;
        _applyGuard(it.action, it.shard, cShard != it.shard, it.target, it.targetSeq, it.alertId, st, m);
    }

    /// @notice Governance-only unfreeze (mirrors vault: threshold pauses, governance unpauses).
    ///         Does not restore anything voided. Necessary: without it, any threshold freeze (incl. a
    ///         griefing one) would kill the shard for good.
    function unfreeze(uint16 shard) external onlyGovernance nonReentrant {
        if (shard > MAX_SHARD_ID) revert BA_ShardOutOfRange();
        uint256 bitPos = L_FROZEN_SHIFT + uint256(shard);
        uint256 l = ledger;
        if ((l >> bitPos) & 1 == 0) revert BA_NotFrozen();
        // R-M3 / N-M1: all voided leaves sealed, or all of them past claimNotAfter everywhere
        if (voidUnsealed[shard] != 0 && block.timestamp <= voidExpiry[shard]) revert BA_VoidNotSealed();
        ledger = l & ~(uint256(1) << bitPos);
        emit ShardUnfrozen(shard, msg.sender);
    }

    /// @notice R-M3: permissionless. Seal leaves of a VOID_BATCH-ed batch into the vault's permanent
    ///         void set (`withdrawalVoided`, all atms). Each leaf is opened against the voided batch's
    ///         leaf root; a leaf already claimed / already sealed is skipped. Works while frozen / halted
    ///         (stop-only). Call repeatedly (any chunking) until `voidUnsealed[shard] == 0`. For a batch past
    ///         its expiry, calling with no leaves drops its remaining count (F5-M1).
    /// @param flatPaths  leaves.length × depth(leafCount) sibling hashes, leaf-major
    function sealVoidedLeaves(BatchMeta calldata m, Leaf[] calldata leaves, bytes32[] calldata flatPaths)
        external
        nonReentrant
    {
        uint256 key = batchKey(m.shard, m.batchSeq);
        bytes32 c = voidedBatchMeta[key];
        if (c == bytes32(0) || c != batchMetaHash(m)) revert BA_NotVoided();
        pvCodec.checkPaths(m, leaves, flatPaths);
        uint256 n = leaves.length;
        bytes32[] memory ids = new bytes32[](n);
        uint256 k;
        for (uint256 j = 0; j < n; j++) {
            Leaf calldata leaf = leaves[j];
            uint256 idx = leaf.index;
            uint256 wordIx = idx >> 8;
            uint256 bit = 1 << (idx & 255);
            uint256 w = claimedBitmap[key][wordIx];
            if (w & bit != 0) continue; // claimed before the void, or already sealed
            claimedBitmap[key][wordIx] = w | bit;
            ids[k++] = leaf.withdrawalId;
        }
        // F5-M1: subtract only from THIS batch. Once the batch is past its own expiry, its whole remaining
        // count is dropped (leaves are dead on every atm; sealing them is optional and counts nothing).
        uint256 bu = batchUnsealed[key];
        uint256 sub = block.timestamp > uint256(m.statusTime) + CLAIM_WINDOW + MAX_STATUS_SKEW ? bu : k;
        if (sub != 0) {
            batchUnsealed[key] = bu - sub;
            voidUnsealed[m.shard] -= sub;
        }
        if (k == 0) return;
        assembly ("memory-safe") {
            mstore(ids, k)
        }
        vault.markVoided(ids);
    }

    /// @notice Governance-only lift of the automatic halt (R2-b / R3: Ethereum-side release only via
    ///         governance). Necessary: otherwise one halt would stop the atm forever. Halt evidence older
    ///         than this moment (NiuMeta time ≤ now) can never re-halt.
    function unhalt() external onlyGovernance nonReentrant {
        uint256 l = ledger;
        if (l & L_HALT_BIT == 0) revert BA_NotHalted();
        ledger = l & ~L_HALT_BIT;
        lastUnhaltAt = uint64(block.timestamp);
        emit Unhalted(msg.sender);
    }

    // ─────────────────────────────────────────────────────────────────────────
    // Internal
    // ─────────────────────────────────────────────────────────────────────────

    function _applyGuard(
        uint8 action,
        uint16 shard,
        bool crossShard,
        bytes32 target,
        uint64 targetSeq,
        bytes32 alertId,
        AnchorState calldata st,
        BatchMeta calldata m
    ) private {
        if (shard > MAX_SHARD_ID) revert BA_ShardOutOfRange();
        if (action == GUARD_VOID_PENDING) {
            AnchorView memory s = _loadRaw(shard, st);
            if (crossShard && s.effCommit != bytes32(0)) revert BA_GuardRoleNotAllowed(); // G-16
            // C-14: a pending that is already matured but not yet promoted (promotion is lazy) can
            // still be voided — stop-only, the shard falls back to the older effective anchor.
            if (s.pendCommit == bytes32(0)) revert BA_NoPending();
            if (s.pendCommit != target || s.seq != targetSeq) revert BA_GuardTargetMismatch();
            voidedTransition[batchKey(shard, s.seq)] = true;
            voidedTransition[uint256(s.pendCommit)] = true; // the commitment itself can never be pending again
            bytes32 voided = s.pendCommit;
            _clearPending(s);
            _storeAnchor(shard, s);
            emit PendingAnchorVoided(shard, s.seq, voided, alertId);
        } else if (action == GUARD_VOID_BATCH) {
            if (crossShard) revert BA_GuardRoleNotAllowed(); // G-16
            if (m.shard != shard || m.batchSeq != targetSeq) revert BA_GuardTargetMismatch();
            uint256 key = batchKey(shard, m.batchSeq);
            bytes32 c = batchCommit[key];
            if (c == bytes32(0) || c == VOIDED || c != batchMetaHash(m) || c != target) {
                revert BA_GuardTargetMismatch();
            }
            batchCommit[key] = VOIDED;
            // R-M3: the void becomes permanent once its leaves are sealed into the vault (any atm);
            // until then the shard cannot be unfrozen. Leaves already claimed are not counted.
            voidedBatchMeta[key] = c;
            uint256 claimed;
            uint256 words = (uint256(m.leafCount) + 255) >> 8;
            for (uint256 wi = 0; wi < words; wi++) {
                uint256 x = claimedBitmap[key][wi];
                while (x != 0) {
                    x &= x - 1;
                    claimed++;
                }
            }
            // F5-M1: per-batch count (no shard-level reset — an expired batch is dropped individually
            // by `sealVoidedLeaves`, so sealing an old batch can never drain a newer batch's count)
            uint256 u = uint256(m.leafCount) - claimed;
            batchUnsealed[key] = u;
            voidUnsealed[shard] += u;
            uint256 e = uint256(m.statusTime) + CLAIM_WINDOW + MAX_STATUS_SKEW;
            if (e > voidExpiry[shard]) voidExpiry[shard] = e;
            emit BatchVoided(shard, m.batchSeq, alertId);
        } else if (action == GUARD_ROLLBACK) {
            // G-4: revert the effective anchor to the previous one. Every batch that depends on the
            // rolled-back anchor (created / joined it, or was built on it after promotion: pendSeq ==
            // effSeq) and every batch of a pending on top of it becomes unclaimable (G-1 refunds them).
            // NOTE: lazy promotion is NOT applied first — a matured-but-unpromoted pending is voided too.
            AnchorView memory s = _loadRaw(shard, st);
            if (s.prevCommit == bytes32(0)) revert BA_NoPrevious();
            if (s.effCommit != target || s.effSeq != targetSeq) revert BA_GuardTargetMismatch();
            if (s.pendCommit != bytes32(0)) {
                voidedTransition[uint256(s.pendCommit)] = true;
                emit PendingAnchorVoided(shard, s.seq, s.pendCommit, alertId);
                _clearPending(s);
            }
            // H-2: every transition after the previous one — the effective's (effSeq), the pending's (seq)
            // and any promoted while frozen with the previous slot pinned — becomes unclaimable. Without a
            // pinned slot this is effSeq and seq (the others in the range were voided pendings already).
            // Bounded: each id needs a dual-proof pending creation.
            for (uint256 q = uint256(s.prevSeq) + 1; q <= s.seq; q++) {
                voidedTransition[batchKey(shard, uint64(q))] = true;
            }
            voidedTransition[uint256(s.effCommit)] = true;
            emit AnchorRolledBack(shard, s.effSeq, s.effCommit, alertId);
            s.effCommit = s.prevCommit;
            s.effEpoch = s.prevEpoch;
            s.effTime = s.prevTime;
            s.effSeq = s.prevSeq;
            s.prevCommit = bytes32(0);
            s.prevEpoch = 0;
            s.prevTime = 0;
            s.prevSeq = 0;
            _storeAnchor(shard, s);
        } else if (action != GUARD_FREEZE) {
            revert BA_BadGuardAction();
        }
        uint256 l = ledger;
        ledger = l | (uint256(1) << (L_FROZEN_SHIFT + uint256(shard)));
        freezeNonce[shard]++;
        emit ShardFrozen(shard, alertId, msg.sender);
    }

    /// @dev EIP-7702 delegation designator `0xef0100 ‖ address` (constructor-only use).
    function _isDelegated(address a) private view returns (bool d) {
        assembly ("memory-safe") {
            if eq(extcodesize(a), 23) {
                let p := mload(0x40)
                extcodecopy(a, p, 0, 3)
                d := eq(shr(232, mload(p)), 0xef0100)
            }
        }
    }

    function _loadRaw(uint16 shard, AnchorState calldata st) private view returns (AnchorView memory) {
        bytes32 h = anchorHash[shard];
        if (h == bytes32(0)) revert BA_ShardNotInitialised();
        if (keccak256(abi.encode(st)) != h) revert BA_BadAnchorPreimage();
        return NiuMetaAnchorCodec.unpackAnchor(st);
    }

    function _clearPending(AnchorView memory s) private pure {
        s.pendCommit = bytes32(0);
        s.pendEpoch = 0;
        s.pendTime = 0;
        s.pendReadyAt = 0;
    }

    /// @dev Load + verify the anchor preimage, reject frozen shards unless `frozenOk` (keep-alive only,
    ///      H-2), promote a matured pending (the old effective anchor becomes the PREVIOUS anchor, G-4).
    ///      A shard whose only anchor is a not-yet-matured activation pending (C-5) is rejected.
    ///      H-2 (user ruling 2026-11-11, option B): on a FROZEN shard a promotion does not displace a
    ///      previous committee that still holds stop rights (same window as `committeeRole`): the pinned
    ///      previous committee keeps ROLLBACK over everything promoted during the freeze — the protection
    ///      the old "no promotion while frozen" rule gave against a forged promoted anchor — and the
    ///      superseded effective commitment is recorded voided (cannot be re-created by replay, P6).
    function _loadAndPromote(uint16 shard, AnchorState calldata st, bool frozenOk)
        private
        returns (AnchorView memory s, bool changed)
    {
        if (shard > MAX_SHARD_ID) revert BA_ShardOutOfRange();
        bool frozen = isFrozen(shard);
        if (frozen && !frozenOk) revert BA_ShardFrozen();
        s = _loadRaw(shard, st);
        if (s.pendCommit != bytes32(0) && block.timestamp >= s.pendReadyAt) {
            if (
                frozen && s.prevCommit != bytes32(0)
                    && block.timestamp - s.prevTime <= maxAnchorAge + anchorDelay + PREV_GRACE
            ) {
                voidedTransition[uint256(s.effCommit)] = true; // superseded, previous slot pinned
            } else if (s.effCommit != bytes32(0)) {
                s.prevCommit = s.effCommit;
                s.prevEpoch = s.effEpoch;
                s.prevTime = s.effTime;
                s.prevSeq = s.effSeq;
            }
            s.effCommit = s.pendCommit;
            s.effEpoch = s.pendEpoch;
            s.effTime = s.pendTime;
            s.effSeq = s.seq;
            _clearPending(s);
            changed = true;
        }
        if (s.effCommit == bytes32(0)) revert BA_ShardNotInitialised();
    }

    /// @dev Turn `s` (memory) into "eff + new pending"; returns pending readyAt.
    function _createPending(uint16 shard, AnchorView memory s, Endpoint memory e, bytes32 n, uint256 age)
        private
        returns (uint256 readyAt)
    {
        uint64 t = _checkNewEnd(s, e, n);
        readyAt = block.timestamp + pendingDelayForAge(age);
        unchecked {
            s.seq += 1;
        }
        s.pendCommit = n;
        s.pendEpoch = e.epoch;
        s.pendTime = t;
        s.pendReadyAt = uint64(readyAt);
        emit PendingAnchorCreated(shard, s.seq, e.epoch, e.committeeRoot);
    }

    /// @dev Validity of a new endpoint `e` (commitment `n`) over the effective anchor of `s`; returns
    ///      its start time clamped to ETH time.
    function _checkNewEnd(AnchorView memory s, Endpoint memory e, bytes32 n) private view returns (uint64 t) {
        // endpoint shape (non-zero roots, epoch ≤ 2^48) is checked by `pvCodec` when decoding
        if (e.epoch <= s.effEpoch) revert BA_EpochNotIncreasing();
        // a voided / rolled-back anchor commitment can never be re-created by replaying its proof
        if (voidedTransition[uint256(n)]) revert BA_TransitionVoided();
        t = e.startTime > block.timestamp ? uint64(block.timestamp) : e.startTime;
        if (t < s.effTime) revert BA_AnchorTimeRegress();
    }

    /// @dev C-12: contract-side double check of the guest's hand-off span rule:
    ///      `prev_start_height ≤ new_start_height ≤ prev_start_height + 201 600`.
    function _checkSpan(uint64 prevStartHeight, uint64 newStartHeight) private pure {
        if (newStartHeight < prevStartHeight || newStartHeight - prevStartHeight > EXPERT_EXIT_UNBONDING_BLOCKS) {
            revert BA_HandoffSpanTooLong();
        }
    }

    /// @dev D-26: SP1 AND RISC Zero over the same public values; either verifier reverts ⇒ whole tx
    ///      reverts. The RISC Zero journal digest is derived here from the single pv buffer, so the
    ///      two systems are bound to byte-identical public values (no second journal argument).
    function _verifyBoth(
        bytes32 vkey,
        bytes32 imageId,
        bytes calldata publicValues,
        bytes calldata sp1Proof,
        bytes calldata r0Seal
    ) private view {
        sp1Verifier.verifyProof(vkey, publicValues, sp1Proof);
        riscZeroVerifier.verify(r0Seal, imageId, sha256(publicValues));
    }

    function _storeAnchor(uint16 shard, AnchorView memory v) private {
        AnchorState memory p = NiuMetaAnchorCodec.packAnchor(v);
        anchorHash[shard] = keccak256(abi.encode(p));
        emit AnchorUpdated(shard, p);
    }

    /// @dev R2-a: sealedMax = max(stored, proven); never decreases.
    function _raiseSealed(uint16 shard, uint256 sealedTotal) private {
        if (sealedTotal > shardSealed[shard]) {
            shardSealed[shard] = sealedTotal;
        }
    }

    /// @dev R2-b replay protection: halt evidence must be newer (NiuMeta time) than the last unhalt.
    function _fresh(uint64 evidenceTime) private view returns (bool) {
        return evidenceTime > lastUnhaltAt;
    }

    function _haltIfFresh(uint16 shard, uint64 evidenceTime) private {
        uint256 l = ledger;
        if (l & L_HALT_BIT != 0 || !_fresh(evidenceTime)) return;
        ledger = l | L_HALT_BIT;
        haltNonce++;
        emit Halted(shard, evidenceTime);
    }




    function _checkBatch(BatchMeta calldata m) private view returns (uint256 key) {
        key = batchKey(m.shard, m.batchSeq);
        bytes32 c = batchCommit[key];
        if (c == bytes32(0) || c == VOIDED || c != batchMetaHash(m)) revert BA_UnknownBatch();
        if (m.pendSeq != 0 && voidedTransition[batchKey(m.shard, m.pendSeq)]) revert BA_TransitionVoided();
    }



    /// @dev Roll the day / hour windows: new day ⇒ both spent counters 0; same day, new hour ⇒
    ///      hourly counter 0. frozenMask and the halt bit always kept.
    function _roll(uint256 l) private view returns (uint256) {
        uint256 t = block.timestamp - deployedAt;
        uint256 d = (t / 1 days) & 0xffffffff;
        uint256 h = (t % 1 days) / 1 hours;
        if ((l >> L_DAY_SHIFT) & 0xffffffff != d) {
            l = (l & L_KEEP_MASK) | (d << L_DAY_SHIFT) | (h << L_HOUR_SHIFT);
        } else if ((l & L_HOUR_MASK) >> L_HOUR_SHIFT != h) {
            l = (l & ~(L_HSPENT_MASK | L_HOUR_MASK)) | (h << L_HOUR_SHIFT);
        }
        return l;
    }

    /// @dev Write both spent counters (callers guarantee dSpent ≤ dailyCap ≤ uint96 and
    ///      hSpent ≤ hourlyCap ≤ uint64).
    function _withSpent(uint256 l, uint256 dSpent, uint256 hSpent) private pure returns (uint256) {
        return (l & ~(L_DSPENT_MASK | L_HSPENT_MASK)) | dSpent | (hSpent << L_HSPENT_SHIFT);
    }


}
