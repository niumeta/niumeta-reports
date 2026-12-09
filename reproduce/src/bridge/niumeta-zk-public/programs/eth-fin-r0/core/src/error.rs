//! Rejection reasons. Any rejection aborts the whole proof (P-5): the guest panics and no receipt exists.

/// Why the statement does not hold (or the witness is malformed). Codes are stable for test reporting only;
/// they never reach the PV.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
#[repr(u16)]
pub enum Reject {
    /// Witness stream truncated, bad magic, bad tag, trailing bytes
    Input = 1,
    /// Network parameters malformed (threshold range, L_max, schedule order, too many entries)
    Params = 2,
    /// Fork schedule has no entry for a needed epoch, or an unknown profile
    ForkUnknown = 3,
    /// Fork profile G (Gloas) is not implemented in this build (fail-closed, P3-B §2.8)
    ForkProfileUnsupported = 4,
    /// Beacon block header does not hash to the checkpoint root
    HeaderRoot = 5,
    /// SSZ (multi)proof does not reconstruct the expected root / helper count mismatch
    Proof = 6,
    /// Registry table structure (order, membership predicate, slashed byte, empty table, count)
    TableStructure = 7,
    /// Registry length / index range exceeds this implementation's limits (n >= 2^32)
    RegistryTooLarge = 8,
    /// Validator public key fails decompression / curve / subgroup / identity checks
    Pubkey = 9,
    /// Diff step: opened set order / coverage / registry shrink / epoch order
    DiffStructure = 10,
    /// P-15 monotonicity: pubkey changed or exit_epoch left FAR_FUTURE→finite→other
    Monotonic = 11,
    /// P-14 cross-check of an opened index against the table failed
    CrossCheck = 12,
    /// Link structure: epochs not strictly increasing, too few links, last link not 1-finality
    LinkStructure = 13,
    /// Attestation data does not match the link / slot-target / committee index rule (P-3)
    AttData = 14,
    /// attesting_indices empty, not strictly increasing, too long, or out of registry range
    AttIndices = 15,
    /// An attester is not in the view or not active at the target epoch (P-5: whole proof rejected)
    Inactive = 16,
    /// Leaves inside a link not strictly ascending (P-1)
    LeafOrder = 17,
    /// Signature undecodable / not in G2 / identity, aggregate pubkey identity, or batch pairing failed
    Signature = 18,
    /// Threshold inequality with drift (§2.4) not met, or arithmetic overflow (P-6)
    Threshold = 19,
    /// View rule: switch to a non-finalized checkpoint, lookahead > L_max, Δ < 1 (P-7)
    View = 20,
    /// Descendant check (S4) failed or out of the block_roots window
    Descendant = 21,
    /// Execution payload extraction (S6) failed
    Exec = 22,
    /// C1 header slot after its epoch start slot
    HeaderSlot = 23,
    /// Mode byte inconsistent with prev_registry_accumulator (rebind ⇔ zero)
    Mode = 24,
}

/// Result alias.
pub type R<T> = Result<T, Reject>;
