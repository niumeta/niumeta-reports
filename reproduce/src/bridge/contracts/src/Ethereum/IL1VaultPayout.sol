// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

/// @title IL1VaultPayout — NiuMeta Ethereum-mainnet vault payout surface (P1)
/// @notice The only interface the batch-withdrawal contract (`atm`) depends on.
/// @dev Semantics enforced by `NiuMetaL1Vault`:
///      - `msg.sender` MUST equal the vault's currently registered `atm()`; anyone else reverts.
///      - Reverts while the vault is paused.
///      - `to != address(0)`, `to != vault`, `amount > 0`; if `fee > 0` then `feeTo != address(0)`,
///        `feeTo != vault` (when `fee == 0`, `feeTo` is ignored).
///      - Accounting cap: cumulative payouts MUST NOT exceed cumulative net deposits
///        (`totalPaidOut + amount + fee <= totalDeposited`), independent of the vault's USDC balance.
///      - Records the nullifier once, transfers `amount` USDC to `to` and, if `fee > 0`, `fee` USDC to
///        `feeTo`; the whole call reverts on any failure (including while paused).
///      - `withdrawalId != 0`; each `withdrawalId` can be paid **at most once, ever** — the vault keeps a
///        global nullifier that survives atm replacement. `withdrawalId` is opaque to the vault; the atm
///        defines it (independent of the atm address, uniquely determined by the NiuMeta egress leaf).
interface IL1VaultPayout {
    /// @notice Emitted on every successful payout (one per withdrawalId).
    /// @dev C-18 (watchtower contract): `payout` emits `Payout(id, atm, to, net, feeTo, fee)`;
    ///      `payoutMany` emits `Payout(id, atm, to, net, 0, 0)` per id and ONE `PayoutManyFee` with the
    ///      merged fee. Per-leaf fees of a merged claim are only in the atm's `Claimed` event. A
    ///      watchtower reconciling outflow MUST read `Payout` AND `PayoutManyFee` (vault) or `Claimed`
    ///      (atm); `Payout` alone under-counts merged fees.
    event Payout(
        bytes32 indexed withdrawalId, address indexed atm, address indexed to, uint256 amount, address feeTo, uint256 fee
    );

    /// @notice Emitted once per successful `payoutMany` with a non-zero merged fee.
    event PayoutManyFee(address indexed atm, address indexed feeTo, uint256 totalFee, uint256 count);

    /// @notice Global payout nullifier (C-13): true iff `withdrawalId` was ever paid, by any atm.
    function withdrawalPaid(bytes32 withdrawalId) external view returns (bool);

    /// @notice R2-a: gross paid (amount + fee) for NiuMeta shard `shard`, summed over every atm ever
    ///         installed (survives D-19 replacement).
    function paidByShard(uint16 shard) external view returns (uint256);

    /// @notice R-M3: true iff `withdrawalId` was permanently voided (never payable by any atm).
    function withdrawalVoided(bytes32 withdrawalId) external view returns (bool);

    /// @notice `withdrawalPaid(id) || withdrawalVoided(id)` (one call for the atm's skip decision).
    function withdrawalBlocked(bytes32 withdrawalId) external view returns (bool);

    /// @notice R-M3: record `ids` as permanently voided. Only the registered atm; works while paused.
    ///         N-M2: ids already paid (`withdrawalPaid`) are skipped (never both paid and voided).
    function markVoided(bytes32[] calldata ids) external;

    /// @notice Accounting TVL `totalDeposited − totalPaidOut` (C-7 TVL-ratio daily cap input).
    ///         Ignores USDC sent outside `deposit*` (never credited) and any external balance change.
    function outstanding() external view returns (uint256);

    /// @notice Pay `amount` USDC to `to` and `fee` USDC to `feeTo` for `withdrawalId`. Only callable by the
    ///         registered atm; reverts if `withdrawalId` is zero or was already paid (by any atm).
    /// @dev C-17: `amount` is the NET amount the recipient receives; the leaf's gross amount equals
    ///      `amount + fee`, and the vault accounts `totalPaidOut += amount + fee`.
    /// @dev R2-a: `paidByShard[shard] + amount + fee` must be ≤ `sealedCap` (the atm's max proven NiuMeta
    ///      sealed total of that shard); reverts otherwise.
    function payout(
        bytes32 withdrawalId,
        address to,
        uint256 amount,
        address feeTo,
        uint256 fee,
        uint16 shard,
        uint256 sealedCap
    ) external;

    /// @notice Batch form of `payout` (D-22): pay `amounts[i]` to `tos[i]` for each `ids[i]`, plus ONE
    ///         merged fee transfer of `totalFee` to `feeTo`.
    /// @dev All-or-nothing. Same per-item rules as `payout` (only atm, not paused, `ids[i] != 0`,
    ///      each id recorded in the SAME global nullifier and payable at most once ever — a repeat
    ///      inside the call or an id already paid by any atm reverts the WHOLE call; `tos[i] ∉ {0, vault}`,
    ///      `amounts[i] > 0`). Arrays must be non-empty and of equal length. Fee rule as `payout`
    ///      (`totalFee > 0` ⇒ `feeTo ∉ {0, vault}`). Accounting cap applies to the sum:
    ///      `totalPaidOut + Σ amounts + totalFee <= totalDeposited`. Emits one `Payout` per id with
    ///      `feeTo = 0, fee = 0` and, if `totalFee > 0`, one `PayoutManyFee`. The caller (atm) MUST NOT
    ///      pass an id it already knows to be paid: skip decisions happen before this call. All ids are
    ///      of shard `shard`; R2-a: `paidByShard[shard] + Σ amounts + totalFee ≤ sealedCap`.
    function payoutMany(
        bytes32[] calldata ids,
        address[] calldata tos,
        uint256[] calldata amounts,
        address feeTo,
        uint256 totalFee,
        uint16 shard,
        uint256 sealedCap
    ) external;
}
