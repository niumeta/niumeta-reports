//! PV v1′ (P3-B V1.2.2 §3.1, 434 B, big-endian). This implementation's own encoder (P3-B §4.1: no shared PV crate).
//!
//! V1.2.2 (feature 201, REIMB-R2): the 402 B verification prefix is unchanged byte for byte; the 32 B
//! `reimb_recipient` is appended at offset 402 and is an **echo** of a private input — not interpreted, not checked,
//! not used to derive any other field (all-zero = volunteer prover). The version byte stays 1.

/// Length of the verification prefix (offsets 0..402; the whole PV up to V1.2.1).
pub const PV_BASE_LEN: usize = 402;
/// `reimb_recipient` (nUSD account, 32 B) at offsets 402..434.
pub const REIMB_RECIPIENT_LEN: usize = 32;
pub const REIMB_RECIPIENT_OFFSET: usize = PV_BASE_LEN;
pub const PV_LEN: usize = PV_BASE_LEN + REIMB_RECIPIENT_LEN;
const _: () = assert!(PV_LEN == 434);
pub const PV_VERSION: u8 = 1;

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
    /// V1.2.2: echoed verbatim from the private input (never interpreted).
    pub reimb_recipient: [u8; 32],
}

impl Pv {
    pub fn encode(&self) -> [u8; PV_LEN] {
        let mut o = [0u8; PV_LEN];
        let mut at = 0usize;
        let mut w = |b: &[u8]| {
            o[at..at + b.len()].copy_from_slice(b);
            at += b.len();
        };
        w(&[PV_VERSION]); //                                0
        w(&self.genesis_validators_root); //                1
        w(&self.prev_checkpoint_epoch.to_be_bytes()); //    33
        w(&self.prev_checkpoint_root); //                   41
        w(&self.new_checkpoint_epoch.to_be_bytes()); //     73
        w(&self.new_checkpoint_root); //                    81
        w(&self.exec_block_number.to_be_bytes()); //        113
        w(&self.exec_block_hash); //                        121
        w(&self.exec_state_root); //                        153
        w(&self.attestation_set_commitment); //             185
        w(&self.fork_version); //                           217
        w(&self.threshold_bps.to_be_bytes()); //            221
        w(&self.participating_balance_gwei.to_be_bytes()); // 223
        w(&self.total_active_balance_gwei.to_be_bytes()); // 231
        w(&self.prev_registry_accumulator); //              239
        w(&self.new_registry_accumulator); //               271
        w(&self.new_beacon_state_root); //                  303
        w(&self.new_checkpoint_block_slot.to_be_bytes()); // 335
        w(&self.network_params_digest); //                  343
        w(&self.prev_fork_version); //                      375
        w(&self.links_verified.to_be_bytes()); //           379
        w(&self.max_lookahead_used.to_be_bytes()); //       383
        w(&[self.finality_rule]); //                        385
        w(&self.drift_inflow_gwei.to_be_bytes()); //        386
        w(&self.drift_outflow_gwei.to_be_bytes()); //       394
        w(&self.reimb_recipient); //                        402 (V1.2.2 echo)
        debug_assert_eq!(at, PV_LEN);
        o
    }
}
