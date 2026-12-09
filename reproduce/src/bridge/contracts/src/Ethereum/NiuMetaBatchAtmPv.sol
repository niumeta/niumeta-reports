// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {NiuMetaBatchAtm} from "./NiuMetaBatchAtm.sol";

/// @title NiuMetaBatchAtmPv — stateless public-values decoder of `NiuMetaBatchAtm` (code-size split, 2026-11-09)
///
/// @notice Pure / view decoding and ALL stateless validation of the three dual-proof public-values
///         layouts v3 (batch, keep-alive, activation; SSoT `P3-A-出金批与保活guest.md` §10). Created by the
///         atm's own constructor (`new`, so its code is fixed by the atm's creation code and its address is
///         an atm immutable covered by the atm codehash); the atm reaches it ONLY through view calls
///         (STATICCALL). No storage, no owner, no constructor argument, no external call, no
///         DELEGATECALL / CALLCODE / SELFDESTRUCT / CREATE*, no SLOAD / SSTORE / TLOAD / TSTORE — the vault
///         runs its verifier structural scan on it and pins its code hash in the atm config hash (C-11).
///
/// @dev Every check reverts with the atm's own custom error (same selector), so the atm's external
///      behaviour is unchanged: `msg.sender` is the atm whose address word 4 must carry, `atmChainId` /
///      `networkId` / `policyDigest` are the atm's immutables passed in. Calling it directly (not from an
///      atm) only answers questions about the caller's own address — it authorizes nothing.
contract NiuMetaBatchAtmPv {
    bytes32 internal constant BATCH_PV_TAG = keccak256("NiuMeta_EthWithdrawBatch_v3");
    bytes32 internal constant KEEPALIVE_PV_TAG = keccak256("NiuMeta_EthAnchorKeepAlive_v3");
    bytes32 internal constant ACTIVATE_PV_TAG = keccak256("NiuMeta_EthShardActivate_v2");
    uint256 internal constant PV_VER_BATCH = 0x0301;
    uint256 internal constant PV_VER_KEEPALIVE = 0x0302;
    uint256 internal constant PV_VER_ACTIVATE = 0x0303;
    uint256 internal constant BATCH_PV_LEN = 23 * 32;
    uint256 internal constant KA_HEADER_WORDS = 6;
    uint256 internal constant KA_ENTRY_WORDS = 12;
    uint256 internal constant ACTIVATE_PV_LEN = 14 * 32;
    uint16 internal constant MAX_SHARD_ID = 39;
    uint256 internal constant MAX_STATUS_SKEW = 15 minutes;
    uint256 internal constant M128 = (uint256(1) << 128) - 1;
    uint256 internal constant M48 = (uint256(1) << 48) - 1;
    bytes32 internal constant LEAF_TAG = keccak256("NiuMeta_EthWithdrawLeaf_v2");
    uint64 internal constant CLAIM_WINDOW = 30 days;
    bytes32 internal constant GUARD_INTENT_DOMAIN = keccak256("NiuMeta_L1BatchAtmGuardIntent_v3");
    uint64 internal constant MAX_GUARD_INTENT_SPAN_SEC = 1200;

    /// @notice Leaf-check parameters (copies of the creating atm's immutables of the same name).
    uint256 public immutable minWithdrawal;
    uint256 public immutable largeThreshold;
    uint256 public immutable largeClaimDelay;
    uint256 public immutable priorityWindow;

    constructor(uint256 minWithdrawal_, uint256 largeThreshold_, uint256 largeClaimDelay_, uint256 priorityWindow_) {
        minWithdrawal = minWithdrawal_;
        largeThreshold = largeThreshold_;
        largeClaimDelay = largeClaimDelay_;
        priorityWindow = priorityWindow_;
    }

    /// @dev Common header v3 (P3-A §10.1): 0 tag · 1 ver_mode · 2 chain_id · 3 network_id · 4 atm.
    function _checkHeader(bytes calldata pv, bytes32 tag, uint256 verMode, uint256 atmChainId, bytes32 networkId)
        private
        view
    {
        if (_word(pv, 0) != tag) revert NiuMetaBatchAtm.BA_BadPvTag();
        if (uint256(_word(pv, 1)) != verMode) revert NiuMetaBatchAtm.BA_BadPvVersion();
        if (uint256(_word(pv, 2)) != block.chainid || uint256(_word(pv, 2)) != atmChainId) {
            revert NiuMetaBatchAtm.BA_ChainIdMismatch();
        }
        if (_word(pv, 3) != networkId) revert NiuMetaBatchAtm.BA_NetworkIdMismatch();
        if (uint256(_word(pv, 4)) != uint256(uint160(msg.sender))) revert NiuMetaBatchAtm.BA_AtmMismatch();
    }

    /// @notice Batch pv layout v3 (23 × 32 B words, P3-A §10.3):
    ///       0–4 header · 5 shard · 6 batch_seq · 7 prev_anchor · 8 prev_start_height · 9 end.epoch ·
    ///       10 end.committee_root · 11 end.pk_root · 12 end.start_height · 13 end.start_time ·
    ///       14 leaf_root · 15 leaf_count · 16 total_amount · 17 fee_recipient · 18 sealed_total ·
    ///       19 status_flags · 20 status_height · 21 status_time · 22 policy_digest
    function decodeBatch(bytes calldata pv, uint256 atmChainId, bytes32 networkId, bytes32 policyDigest)
        external
        view
        returns (NiuMetaBatchAtm.BatchPv memory r)
    {
        if (pv.length != BATCH_PV_LEN) revert NiuMetaBatchAtm.BA_BadPvLength();
        _checkHeader(pv, BATCH_PV_TAG, PV_VER_BATCH, atmChainId, networkId);
        if (_word(pv, 22) != policyDigest) revert NiuMetaBatchAtm.BA_PolicyMismatch();
        r.shard = _u16(_word(pv, 5));
        if (r.shard > MAX_SHARD_ID) revert NiuMetaBatchAtm.BA_ShardOutOfRange();
        r.batchSeq = _u64(_word(pv, 6));
        r.prevAnchor = _word(pv, 7);
        r.prevStartHeight = _u64(_word(pv, 8));
        r.end = _endpoint(pv, 9);
        r.leafRoot = _word(pv, 14);
        uint256 lc = uint256(_word(pv, 15));
        if (lc > type(uint32).max) revert NiuMetaBatchAtm.BA_BadBatchFields();
        r.leafCount = uint32(lc);
        r.totalAmount = uint256(_word(pv, 16));
        uint256 fr = uint256(_word(pv, 17));
        if (fr > type(uint160).max) revert NiuMetaBatchAtm.BA_BadBatchFields();
        r.feeRecipient = address(uint160(fr));
        (r.sealedTotal, r.halt) = _status(_word(pv, 18), _word(pv, 19));
        _u64(_word(pv, 20)); // status_height: range-checked only (bound by the proof)
        r.statusTime = _statusTime(_word(pv, 21));
    }

    /// @notice Keep-alive pv v3: 6 header words (0–4 common · 5 count) + count × 12-word entries
    ///         (0 shard · 1 prev_anchor · 2 prev_start_height · 3–7 endpoint · 8 sealed_total ·
    ///         9 status_flags · 10 status_time · 11 committee_unchanged). Entries strictly ascending by shard.
    function decodeKeepAlive(bytes calldata pv, uint256 atmChainId, bytes32 networkId)
        external
        view
        returns (NiuMetaBatchAtm.KaEntry[] memory es)
    {
        uint256 len = pv.length;
        if (len < KA_HEADER_WORDS * 32 || (len - KA_HEADER_WORDS * 32) % (KA_ENTRY_WORDS * 32) != 0) {
            revert NiuMetaBatchAtm.BA_BadPvLength();
        }
        _checkHeader(pv, KEEPALIVE_PV_TAG, PV_VER_KEEPALIVE, atmChainId, networkId);
        uint256 count = uint256(_word(pv, 5));
        if (count == 0 || count != (len - KA_HEADER_WORDS * 32) / (KA_ENTRY_WORDS * 32)) {
            revert NiuMetaBatchAtm.BA_BadPvLength();
        }
        es = new NiuMetaBatchAtm.KaEntry[](count);
        for (uint256 i = 0; i < count; i++) {
            uint256 w = KA_HEADER_WORDS + i * KA_ENTRY_WORDS;
            NiuMetaBatchAtm.KaEntry memory e = es[i];
            e.shard = _u16(_word(pv, w));
            if (i > 0 && e.shard <= es[i - 1].shard) revert NiuMetaBatchAtm.BA_KeepAliveShardOrder();
            e.prevAnchor = _word(pv, w + 1);
            e.prevStartHeight = _u64(_word(pv, w + 2));
            e.end = _endpoint(pv, w + 3);
            (e.sealedTotal, e.halt) = _status(_word(pv, w + 8), _word(pv, w + 9));
            e.statusTime = _statusTime(_word(pv, w + 10));
            uint256 u = uint256(_word(pv, w + 11));
            if (u > 1) revert NiuMetaBatchAtm.BA_BadBatchFields();
            e.committeeUnchanged = u == 1;
        }
    }

    /// @notice Activation pv v2 (14 words): 0–4 header · 5 sponsor_shard · 6 sponsor_prev_anchor ·
    ///         7 sponsor_prev_start_height · 8 shard · 9–13 endpoint.
    function decodeActivate(bytes calldata pv, uint256 atmChainId, bytes32 networkId)
        external
        view
        returns (uint16 sponsor, bytes32 sponsorPrevAnchor, uint16 shard, NiuMetaBatchAtm.Endpoint memory e)
    {
        if (pv.length != ACTIVATE_PV_LEN) revert NiuMetaBatchAtm.BA_BadPvLength();
        _checkHeader(pv, ACTIVATE_PV_TAG, PV_VER_ACTIVATE, atmChainId, networkId);
        sponsor = _u16(_word(pv, 5));
        shard = _u16(_word(pv, 8));
        if (shard > MAX_SHARD_ID) revert NiuMetaBatchAtm.BA_ShardOutOfRange();
        if (shard == sponsor) revert NiuMetaBatchAtm.BA_SelfSponsor();
        sponsorPrevAnchor = _word(pv, 6);
        e = _endpoint(pv, 9);
    }

    // ─────────────────────────────────────────────────────────────────────────
    // Claim-path checks (stateless part of the atm's former `_checkLeaf` / `_checkPath`)
    // ─────────────────────────────────────────────────────────────────────────

    /// @notice `claim`: path length = depth(leafCount), then every stateless leaf check (see `_checkLeaf`).
    function checkLeaf(
        NiuMetaBatchAtm.BatchMeta calldata m,
        NiuMetaBatchAtm.Leaf calldata leaf,
        uint256 fee,
        bytes32[] calldata path,
        address caller
    ) external view {
        uint256 depth = _depth(m.leafCount);
        if (path.length != depth) revert NiuMetaBatchAtm.BA_BadPathLength();
        _checkLeaf(m, leaf, fee, path, 0, depth, caller);
    }

    /// @notice `claimMany`: flatPaths length = n × depth, then every leaf in order (first failure reverts,
    ///         exactly as the atm's per-leaf loop would — no stateless failure is ever a "skip").
    function checkLeaves(
        NiuMetaBatchAtm.BatchMeta calldata m,
        NiuMetaBatchAtm.Leaf[] calldata leaves,
        uint256[] calldata fees,
        bytes32[] calldata flatPaths,
        address caller
    ) external view {
        uint256 depth = _depth(m.leafCount);
        uint256 n = leaves.length;
        if (flatPaths.length != n * depth) revert NiuMetaBatchAtm.BA_BadPathLength();
        for (uint256 k = 0; k < n; k++) {
            _checkLeaf(m, leaves[k], fees[k], flatPaths, k * depth, depth, caller);
        }
    }

    /// @notice `sealVoidedLeaves`: flatPaths length, then per leaf index range + Merkle opening only.
    function checkPaths(
        NiuMetaBatchAtm.BatchMeta calldata m,
        NiuMetaBatchAtm.Leaf[] calldata leaves,
        bytes32[] calldata flatPaths
    ) external pure {
        uint256 depth = _depth(m.leafCount);
        uint256 n = leaves.length;
        if (flatPaths.length != n * depth) revert NiuMetaBatchAtm.BA_BadPathLength();
        for (uint256 j = 0; j < n; j++) {
            if (leaves[j].index >= m.leafCount) revert NiuMetaBatchAtm.BA_IndexOutOfRange();
            _checkPath(m, leaves[j], flatPaths, j * depth, depth);
        }
    }

    /// @dev Merkle (keccak(left ‖ right), direction from index bits), timing, priority, fee checks.
    function _checkLeaf(
        NiuMetaBatchAtm.BatchMeta calldata m,
        NiuMetaBatchAtm.Leaf calldata leaf,
        uint256 fee,
        bytes32[] calldata path,
        uint256 off,
        uint256 depth,
        address caller
    ) private view {
        if (leaf.index >= m.leafCount) revert NiuMetaBatchAtm.BA_IndexOutOfRange();
        if (leaf.recipient == address(0)) revert NiuMetaBatchAtm.BA_BadRecipient();
        if (leaf.withdrawalId == bytes32(0)) revert NiuMetaBatchAtm.BA_BadBatchFields();
        // D-21: minimum amount (also ⇒ amount > 0), and the user-signed fee cap must leave a net:
        // fee ≤ maxFee < amount ⇒ net > 0 ⇒ the net payout always consumes the vault nullifier.
        if (leaf.amount < minWithdrawal) revert NiuMetaBatchAtm.BA_BelowMinimum();
        if (leaf.maxFee >= leaf.amount) revert NiuMetaBatchAtm.BA_MaxFeeNotBelowAmount();
        if (fee > leaf.maxFee) revert NiuMetaBatchAtm.BA_FeeExceedsMax();
        // N-M1 hardening: a leaf's deadline lies within CLAIM_WINDOW of its proof's status time (guest
        // rule, re-checked here so the expiry-based unfreeze holds on this atm even for a buggy guest)
        if (leaf.claimNotAfter > uint256(m.statusTime) + CLAIM_WINDOW) revert NiuMetaBatchAtm.BA_LeafExpired();
        _checkPath(m, leaf, path, off, depth);
        uint256 ready = m.readyAt;
        if (leaf.amount >= largeThreshold) {
            uint256 lr = uint256(m.submittedAt) + largeClaimDelay;
            if (lr > ready) ready = lr;
        }
        if (block.timestamp < ready) revert NiuMetaBatchAtm.BA_NotReady();
        if (m.feeRecipient != address(0) && block.timestamp < ready + priorityWindow && caller != m.feeRecipient) {
            revert NiuMetaBatchAtm.BA_PriorityWindow();
        }
    }

    function _checkPath(
        NiuMetaBatchAtm.BatchMeta calldata m,
        NiuMetaBatchAtm.Leaf calldata leaf,
        bytes32[] calldata path,
        uint256 off,
        uint256 depth
    ) private pure {
        bytes32 h = keccak256(
            abi.encode(
                LEAF_TAG,
                m.shard,
                m.batchSeq,
                leaf.index,
                leaf.withdrawalId,
                leaf.recipient,
                leaf.amount,
                leaf.maxFee,
                leaf.claimNotAfter
            )
        );
        uint256 idx = leaf.index;
        for (uint256 i = 0; i < depth; i++) {
            bytes32 sib = path[off + i];
            assembly ("memory-safe") {
                switch and(shr(i, idx), 1)
                case 0 {
                    mstore(0x00, h)
                    mstore(0x20, sib)
                }
                default {
                    mstore(0x00, sib)
                    mstore(0x20, h)
                }
                h := keccak256(0x00, 0x40)
            }
        }
        if (h != m.leafRoot) revert NiuMetaBatchAtm.BA_BadMerklePath();
    }

    function _depth(uint32 n) private pure returns (uint256 d) {
        uint256 x = 1;
        while (x < n) {
            x <<= 1;
            d++;
        }
    }

    /// @notice Guard intent window checks (span ≤ 1 200 s, now inside) and the co-signed body hash
    ///         `keccak256(abi.encode(GUARD_INTENT_DOMAIN, chainid, atm = msg.sender, intent fields…))`.
    function guardIntentBodyHash(NiuMetaBatchAtm.GuardIntent calldata it) external view returns (bytes32) {
        if (it.validAfter >= it.validBefore || it.validBefore - it.validAfter > MAX_GUARD_INTENT_SPAN_SEC) {
            revert NiuMetaBatchAtm.BA_IntentWindowInvalid();
        }
        if (block.timestamp < it.validAfter || block.timestamp > it.validBefore) {
            revert NiuMetaBatchAtm.BA_IntentOutsideWindow();
        }
        return keccak256(
            abi.encode(
                GUARD_INTENT_DOMAIN,
                block.chainid,
                msg.sender,
                it.alertId,
                it.validAfter,
                it.validBefore,
                it.action,
                it.shard,
                it.target,
                it.targetSeq
            )
        );
    }

    /// @dev Endpoint shape (moved from the atm's `_checkNewEnd`): non-zero committee / pk roots, epoch ≤ 2^48.
    ///      A 0-hop entry's endpoint equals the stored effective one, which was built from a valid endpoint, so
    ///      applying the shape check to every decoded endpoint changes no acceptance.
    function _endpoint(bytes calldata pv, uint256 w) private pure returns (NiuMetaBatchAtm.Endpoint memory e) {
        e = NiuMetaBatchAtm.Endpoint({
            epoch: _u64(_word(pv, w)),
            committeeRoot: _word(pv, w + 1),
            pkRoot: _word(pv, w + 2),
            startHeight: _u64(_word(pv, w + 3)),
            startTime: _u64(_word(pv, w + 4))
        });
        if (e.committeeRoot == bytes32(0) || e.pkRoot == bytes32(0) || e.epoch > M48) {
            revert NiuMetaBatchAtm.BA_BadEndpoint();
        }
    }

    function _status(bytes32 sealedWord, bytes32 flagsWord) private pure returns (uint256 sealedTotal, bool halt) {
        sealedTotal = uint256(sealedWord);
        uint256 f = uint256(flagsWord);
        if (sealedTotal > M128 || f > 1) revert NiuMetaBatchAtm.BA_BadBatchFields();
        halt = f == 1;
    }

    /// @dev R-L2: status time may lead Ethereum time by at most MAX_STATUS_SKEW.
    function _statusTime(bytes32 w) private view returns (uint64 t) {
        t = _u64(w);
        if (t > block.timestamp + MAX_STATUS_SKEW) revert NiuMetaBatchAtm.BA_StatusFromFuture();
    }

    function _word(bytes calldata pv, uint256 i) private pure returns (bytes32 w) {
        assembly ("memory-safe") {
            w := calldataload(add(pv.offset, mul(i, 32)))
        }
    }

    function _u16(bytes32 w) private pure returns (uint16) {
        if (uint256(w) > type(uint16).max) revert NiuMetaBatchAtm.BA_ShardOutOfRange();
        return uint16(uint256(w));
    }

    function _u64(bytes32 w) private pure returns (uint64) {
        if (uint256(w) > type(uint64).max) revert NiuMetaBatchAtm.BA_BadEndpoint();
        return uint64(uint256(w));
    }
}
