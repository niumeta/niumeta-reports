//! Rejection codes. Any `Err` ⇒ the guest panics ⇒ no proof (P-5: a single bad item rejects the whole proof).
//! Codes are this implementation's own; P3-B §4.3 only asks for "同类错误码" (same class), not equal numbers.

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
#[repr(u16)]
pub enum Error {
    /// witness truncated / trailing bytes / bad tag / bad counts
    Wire = 1,
    /// network parameters malformed (T, L_max, fork schedule)
    Params = 2,
    /// epoch outside the fork schedule, or not an E-tier fork (this guest implements E only)
    ForkUnsupported = 3,
    /// SSZ shape / merkleization error
    Ssz = 4,
    /// block header root ≠ checkpoint root, or state fields root ≠ header.state_root, or a leaf ≠ its field root
    Opening = 5,
    /// P-11: view state's genesis_validators_root / fork.current_version ≠ network parameters
    NetworkCrossCheck = 6,
    /// registry SSZ root ≠ state field (rebind / diff)
    RegistryRoot = 7,
    /// member table structure (order, bounds, stale record, slashed byte, empty)
    Table = 8,
    /// public key coordinates invalid (encoding / not on curve / not in G1 / infinity / compress ≠ SSZ pubkey)
    PubkeyInvalid = 9,
    /// diff: open set order / bounds / missing new index
    DiffShape = 10,
    /// P-15: pubkey changed, or exit_epoch not (unchanged ∨ FAR→finite)
    DiffMonotonic = 11,
    /// P-14: opened index membership / record disagrees with the table
    DiffCrossCheck = 12,
    /// view switch target is not a proven-finalized checkpoint of this chain, or not newer than the view
    ViewNotFinal = 13,
    /// S4: block_roots ancestry check failed / out of window
    Ancestry = 14,
    /// link source/target chaining, epoch order
    LinkChain = 15,
    /// P-7: Δ ∉ [1, L_max]
    Lookahead = 16,
    /// attestation data (source/target/slot/index) mismatch (P-3)
    AttData = 17,
    /// attesting_indices empty / not strictly increasing / ≥ n / not in table / not active (P-1)
    AttIndices = 18,
    /// leaves not strictly ascending within a link (P-1, §1.5)
    LeafOrder = 19,
    /// signature encoding / subgroup / infinity, or aggregate pubkey infinity (P-4)
    Signature = 20,
    /// batched pairing check failed (P-13)
    BatchVerify = 21,
    /// threshold inequality false / overflow / W = 0 (P-6)
    Threshold = 22,
    /// finality rule: < 2 links, or last link not consecutive (S3), or final view ≠ C1
    Finality = 23,
    /// C1 header slot / execution payload extraction
    Execution = 24,
    /// §2.1.2 view rule: forced switch impossible, or witness transition flag disagrees with the rule
    ViewRule = 25,
    /// P-21 arithmetic domain (epoch ≥ 2^58)
    Arith = 26,
}

pub type R<T> = core::result::Result<T, Error>;
