//! Public values PV v1′ (P3-B V1.2.2 §3.1): exactly 434 bytes, integers big-endian, committed with `commit_slice`
//! (P-12). Bytes 0..402 are the finality statement's output ([`Pv::encode`]); bytes 402..434 are `reimb_recipient`
//! (feature 201), echoed verbatim from the private input by [`with_reimb_recipient`] — never interpreted, never
//! checked, never used to derive any other field (all-zero = volunteer). The version byte stays 1.

/// Length of the statement part (offsets 0..402; the whole PV up to P3-B V1.2.1).
pub const PV_BASE_LEN: usize = 402;
/// `reimb_recipient` length (P3-B V1.2.2 §3.1, offset 402).
pub const REIMB_RECIPIENT_LEN: usize = 32;
/// PV length (P3-B V1.2.2).
pub const PV_LEN: usize = PV_BASE_LEN + REIMB_RECIPIENT_LEN;
const _: () = assert!(PV_LEN == 434);
/// PV version byte.
pub const PV_VERSION: u8 = 1;
/// Finality rule: 1-finality.
pub const FINALITY_RULE_ONE: u8 = 1;

/// PV fields (this implementation's own encoder; L3 has an independent decoder).
#[derive(Clone, Copy, Debug, PartialEq, Eq, Default)]
#[allow(missing_docs)]
pub struct Pv {
    pub genesis_validators_root: [u8; 32],
    pub prev_checkpoint_epoch: u64,
    pub prev_checkpoint_root: [u8; 32],
    pub new_checkpoint_epoch: u64,
    pub new_checkpoint_root: [u8; 32],
    pub exec_block_number: u64,
    pub exec_block_hash: [u8; 32],
    pub exec_state_root: [u8; 32],
    pub attestation_set_commitment: [u8; 32],
    pub fork_version: [u8; 4],
    pub threshold_bps: u16,
    pub participating_balance_gwei: u64,
    pub total_active_balance_gwei: u64,
    pub prev_registry_accumulator: [u8; 32],
    pub new_registry_accumulator: [u8; 32],
    pub new_beacon_state_root: [u8; 32],
    pub new_checkpoint_block_slot: u64,
    pub network_params_digest: [u8; 32],
    pub prev_fork_version: [u8; 4],
    pub links_verified: u32,
    pub max_lookahead_used: u16,
    pub finality_rule: u8,
    pub drift_inflow_gwei: u64,
    pub drift_outflow_gwei: u64,
}

impl Pv {
    /// Encode the statement part (offsets 0..402).
    pub fn encode(&self) -> [u8; PV_BASE_LEN] {
        let mut o = [0u8; PV_BASE_LEN];
        let mut at = 0usize;
        let mut put = |b: &[u8]| {
            o[at..at + b.len()].copy_from_slice(b);
            at += b.len();
        };
        put(&[PV_VERSION]);
        put(&self.genesis_validators_root);
        put(&self.prev_checkpoint_epoch.to_be_bytes());
        put(&self.prev_checkpoint_root);
        put(&self.new_checkpoint_epoch.to_be_bytes());
        put(&self.new_checkpoint_root);
        put(&self.exec_block_number.to_be_bytes());
        put(&self.exec_block_hash);
        put(&self.exec_state_root);
        put(&self.attestation_set_commitment);
        put(&self.fork_version);
        put(&self.threshold_bps.to_be_bytes());
        put(&self.participating_balance_gwei.to_be_bytes());
        put(&self.total_active_balance_gwei.to_be_bytes());
        put(&self.prev_registry_accumulator);
        put(&self.new_registry_accumulator);
        put(&self.new_beacon_state_root);
        put(&self.new_checkpoint_block_slot.to_be_bytes());
        put(&self.network_params_digest);
        put(&self.prev_fork_version);
        put(&self.links_verified.to_be_bytes());
        put(&self.max_lookahead_used.to_be_bytes());
        put(&[self.finality_rule]);
        put(&self.drift_inflow_gwei.to_be_bytes());
        put(&self.drift_outflow_gwei.to_be_bytes());
        debug_assert_eq!(at, PV_BASE_LEN);
        o
    }
}

/// The full 434-byte PV: `base` (0..402) followed by `recipient` (402..434), both copied verbatim.
pub fn with_reimb_recipient(base: &[u8; PV_BASE_LEN], recipient: &[u8; REIMB_RECIPIENT_LEN]) -> [u8; PV_LEN] {
    let mut o = [0u8; PV_LEN];
    o[..PV_BASE_LEN].copy_from_slice(base);
    o[PV_BASE_LEN..].copy_from_slice(recipient);
    o
}

// Field offsets pinned by P3-B §3.1 (compile-time check of the layout arithmetic).
const _: () = assert!(1 + 32 + 8 + 32 + 8 + 32 + 8 + 32 + 32 + 32 + 4 + 2 + 8 + 8 + 32 + 32 + 32 + 8 + 32 + 4 + 4 + 2 + 1 + 8 + 8 == PV_BASE_LEN);
