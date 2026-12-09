// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {NiuMetaBatchAtm} from "./NiuMetaBatchAtm.sol";

/// @title NiuMetaBatchAtmLens — stateless read helper for `NiuMetaBatchAtm` (no authority, no storage)
/// @notice The atm keeps its derived views internal to stay under the EIP-170 code-size limit. This
///         lens mirrors them for watchtowers, provers and tests, reading only the atm's public
///         immutables / storage getters. It is NOT on any payout or authorization path and is not
///         part of the installable-atm configuration; if it ever disagrees with the atm, the atm's
///         internal function (same name) is normative.
contract NiuMetaBatchAtmLens {
    function anchorCommitOf(NiuMetaBatchAtm a, uint16 shard, NiuMetaBatchAtm.Endpoint memory e)
        public
        view
        returns (bytes32)
    {
        return keccak256(
            abi.encode(
                a.ANCHOR_COMMIT_TAG(), a.networkId(), shard, e.epoch, e.committeeRoot, e.pkRoot, e.startHeight, e.startTime
            )
        );
    }

    function leafHashOf(NiuMetaBatchAtm a, uint16 shard, uint64 batchSeq, NiuMetaBatchAtm.Leaf memory l)
        external
        pure
        returns (bytes32)
    {
        a;
        return keccak256(
            abi.encode(
                keccak256("NiuMeta_EthWithdrawLeaf_v2"),
                shard,
                batchSeq,
                l.index,
                l.withdrawalId,
                l.recipient,
                l.amount,
                l.maxFee,
                l.claimNotAfter
            )
        );
    }

    function batchMetaHash(NiuMetaBatchAtm a, NiuMetaBatchAtm.BatchMeta memory m) external pure returns (bytes32) {
        a;
        return keccak256(abi.encode(keccak256("NiuMeta_EthWithdrawBatchMeta_v1"), m));
    }

    function batchKey(NiuMetaBatchAtm a, uint16 shard, uint64 seq) public pure returns (uint256) {
        a;
        return (uint256(shard) << 64) | uint256(seq);
    }

    function pendingDelayForAge(NiuMetaBatchAtm a, uint256 age) external view returns (uint256 delay) {
        if (age > a.maxAnchorAge()) revert NiuMetaBatchAtm.BA_AnchorTooOld();
        delay = a.anchorDelay();
        uint256 kp = a.KEEPALIVE_PERIOD();
        if (age > kp) delay += ((age - kp) * a.d13SlopeBps()) / 10_000;
        uint256 room = a.UNBONDING_SECONDS() - a.unbondingSafetyMargin() - age;
        if (delay > room) delay = room;
    }

    function dailyCapOf(NiuMetaBatchAtm a, uint256 day) public view returns (uint256) {
        uint256 c = a.dailyCapInitial() + a.dailyCapStep() * day;
        uint256 f = a.dailyCapFinal();
        return c > f ? f : c;
    }

    function hourlyCapOf(NiuMetaBatchAtm a, uint256 day) public view returns (uint256) {
        uint256 c = a.hourlyCapInitial() + a.hourlyCapStep() * day;
        uint256 f = a.hourlyCapFinal();
        return c > f ? f : c;
    }

    function tvlCapFor(NiuMetaBatchAtm a, uint256 spentTodayGross) external view returns (uint256) {
        return ((a.vault().outstanding() + spentTodayGross) * a.tvlCapBps()) / 10_000;
    }

    function currentDay(NiuMetaBatchAtm a) public view returns (uint256) {
        return (block.timestamp - a.deployedAt()) / 1 days;
    }

    /// @dev Ledger after the fixed day / hour roll (same rule as the atm's `_roll`).
    function _rolled(NiuMetaBatchAtm a) internal view returns (uint256 l) {
        l = a.ledger();
        uint256 t = block.timestamp - a.deployedAt();
        uint256 d = (t / 1 days) & 0xffffffff;
        uint256 h = (t % 1 days) / 1 hours;
        if ((l >> 96) & 0xffffffff != d) return 0;
        if ((l >> 232) & 0xff != h) l &= ~(((uint256(1) << 64) - 1) << 168);
    }

    function spentToday(NiuMetaBatchAtm a) external view returns (uint256) {
        return _rolled(a) & ((uint256(1) << 96) - 1);
    }

    function spentThisHour(NiuMetaBatchAtm a) external view returns (uint256) {
        return (_rolled(a) >> 168) & ((uint256(1) << 64) - 1);
    }

    function isClaimed(NiuMetaBatchAtm a, uint16 shard, uint64 seq, uint32 index) external view returns (bool) {
        return a.claimedBitmap(batchKey(a, shard, seq), index >> 8) & (1 << (index & 255)) != 0;
    }

    function guardIntentBodyHash(NiuMetaBatchAtm a, NiuMetaBatchAtm.GuardIntent memory it)
        external
        view
        returns (bytes32)
    {
        return keccak256(
            abi.encode(
                a.GUARD_INTENT_DOMAIN(),
                block.chainid,
                address(a),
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
}
