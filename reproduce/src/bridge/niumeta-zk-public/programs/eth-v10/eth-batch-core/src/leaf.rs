//! Ethereum burn-egress leaf v2 (P3-A §10.6, G-1) and the NiuMeta egress status leaf (§10.7),
//! both committed by NiuMeta under the block-header `burn_egress_root` (blake3 keyed Merkle tree,
//! same scheme as the 6.2.3 `withdrawal` guest: leaf = blake3(0x00 ‖ key ‖ data),
//! node = blake3(0x01 ‖ l ‖ r)). `burn_egress_root` is bound into the bridge-witness BLS message.
//!
//! **NiuMeta side (P2) must emit byte-identical leaves.**
//!
//! Egress leaf v2 (78 B), key = `blake3("NiuMeta_BurnEgressEth_v2" ‖ egress_outbox_id)`:
//! ```text
//! version (1) = 0x02 ‖ egress_outbox_id (32) ‖ recipient (20) ‖ amount_usdc6 (8 LE)
//! ‖ max_fee_usdc6 (8 LE) ‖ claim_not_after (8 LE, unix s) ‖ durable_head_sealed (1) = 0x01
//! ```
//! Status leaf (36 B), key = `blake3("NiuMeta_EthEgressState_v1" ‖ shard LE)`:
//! ```text
//! version (1) = 0x01 ‖ shard (2 LE) ‖ height (8 LE) ‖ time (8 LE, unix s)
//! ‖ sealed_total_usdc6 (16 LE) ‖ flags (1; bit 0 = halt, other bits 0)
//! ```
//! Prefixes and lengths differ from the 70-byte v1 and the 69-byte Arbitrum leaves, so no leaf of
//! one format can be opened as another.

use crate::abi::{LeafPolicy, STATUS_FLAG_HALT};

pub const ETH_EGRESS_LEAF_VERSION: u8 = 0x02;
pub const ETH_EGRESS_LEAF_LEN: usize = 78;
pub const ETH_EGRESS_LEAF_KEY_PREFIX: &[u8] = b"NiuMeta_BurnEgressEth_v2";

pub const STATUS_LEAF_VERSION: u8 = 0x01;
pub const STATUS_LEAF_LEN: usize = 36;
pub const STATUS_LEAF_KEY_PREFIX: &[u8] = b"NiuMeta_EthEgressState_v1";

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct EthEgressLeaf {
    pub egress_outbox_id: [u8; 32],
    pub recipient: [u8; 20],
    pub amount_usdc6: u64,
    pub max_fee_usdc6: u64,
    pub claim_not_after: u64,
}

impl EthEgressLeaf {
    pub fn encode(&self) -> [u8; ETH_EGRESS_LEAF_LEN] {
        let mut o = [0u8; ETH_EGRESS_LEAF_LEN];
        o[0] = ETH_EGRESS_LEAF_VERSION;
        o[1..33].copy_from_slice(&self.egress_outbox_id);
        o[33..53].copy_from_slice(&self.recipient);
        o[53..61].copy_from_slice(&self.amount_usdc6.to_le_bytes());
        o[61..69].copy_from_slice(&self.max_fee_usdc6.to_le_bytes());
        o[69..77].copy_from_slice(&self.claim_not_after.to_le_bytes());
        o[77] = 1;
        o
    }

    /// Strict parse + context-free field rules (panics): version, sealed flag, non-zero id /
    /// recipient / amount, `max_fee < amount` (the contract rejects `maxFee ≥ amount`).
    pub fn parse_strict(d: &[u8]) -> Self {
        assert_eq!(d.len(), ETH_EGRESS_LEAF_LEN, "eth egress leaf: bad length");
        assert_eq!(d[0], ETH_EGRESS_LEAF_VERSION, "eth egress leaf: bad version");
        assert_eq!(d[77], 1, "eth egress leaf: durable_head_sealed must be 1");
        let mut id = [0u8; 32];
        id.copy_from_slice(&d[1..33]);
        let mut to = [0u8; 20];
        to.copy_from_slice(&d[33..53]);
        let amount = u64::from_le_bytes(d[53..61].try_into().unwrap());
        let max_fee = u64::from_le_bytes(d[61..69].try_into().unwrap());
        let cna = u64::from_le_bytes(d[69..77].try_into().unwrap());
        assert_ne!(id, [0u8; 32], "eth egress leaf: zero egress_outbox_id");
        assert_ne!(to, [0u8; 20], "eth egress leaf: zero recipient");
        assert_ne!(amount, 0, "eth egress leaf: zero amount");
        assert!(max_fee < amount, "eth egress leaf: max_fee must be < amount");
        EthEgressLeaf { egress_outbox_id: id, recipient: to, amount_usdc6: amount, max_fee_usdc6: max_fee, claim_not_after: cna }
    }

    /// Context rules (panics): G-7 `min_withdrawal ≤ amount ≤ hourlyCapOf(d − 1)` at `now`
    /// (status time), G-1 ③ `now < claim_not_after ≤ now + claim_window`.
    pub fn check_policy(&self, p: &LeafPolicy, now: u64) {
        assert!(self.amount_usdc6 >= p.min_withdrawal, "eth egress leaf: amount below min_withdrawal");
        assert!((self.amount_usdc6 as u128) <= p.leaf_cap(now), "eth egress leaf: amount above hourlyCapOf(d-1)");
        assert!(self.claim_not_after > now, "eth egress leaf: claim_not_after already expired");
        assert!(
            self.claim_not_after as u128 <= now as u128 + p.claim_window as u128,
            "eth egress leaf: claim_not_after beyond claim window"
        );
    }
}

pub fn eth_egress_leaf_key(egress_outbox_id: &[u8; 32]) -> [u8; 32] {
    let mut h = blake3::Hasher::new();
    h.update(ETH_EGRESS_LEAF_KEY_PREFIX);
    h.update(egress_outbox_id);
    *h.finalize().as_bytes()
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct StatusLeaf {
    pub shard: u16,
    pub height: u64,
    pub time: u64,
    pub sealed_total: u128,
    pub flags: u8,
}

impl StatusLeaf {
    pub fn encode(&self) -> [u8; STATUS_LEAF_LEN] {
        let mut o = [0u8; STATUS_LEAF_LEN];
        o[0] = STATUS_LEAF_VERSION;
        o[1..3].copy_from_slice(&self.shard.to_le_bytes());
        o[3..11].copy_from_slice(&self.height.to_le_bytes());
        o[11..19].copy_from_slice(&self.time.to_le_bytes());
        o[19..35].copy_from_slice(&self.sealed_total.to_le_bytes());
        o[35] = self.flags;
        o
    }

    /// Strict parse (panics): version, reserved flag bits zero, non-zero time.
    pub fn parse_strict(d: &[u8]) -> Self {
        assert_eq!(d.len(), STATUS_LEAF_LEN, "status leaf: bad length");
        assert_eq!(d[0], STATUS_LEAF_VERSION, "status leaf: bad version");
        let flags = d[35];
        assert_eq!(flags & !STATUS_FLAG_HALT, 0, "status leaf: reserved flag bits set");
        let s = StatusLeaf {
            shard: u16::from_le_bytes([d[1], d[2]]),
            height: u64::from_le_bytes(d[3..11].try_into().unwrap()),
            time: u64::from_le_bytes(d[11..19].try_into().unwrap()),
            sealed_total: u128::from_le_bytes(d[19..35].try_into().unwrap()),
            flags,
        };
        assert_ne!(s.time, 0, "status leaf: zero time");
        s
    }

    pub fn key(&self) -> [u8; 32] {
        status_leaf_key(self.shard)
    }
}

pub fn status_leaf_key(shard: u16) -> [u8; 32] {
    let mut h = blake3::Hasher::new();
    h.update(STATUS_LEAF_KEY_PREFIX);
    h.update(&shard.to_le_bytes());
    *h.finalize().as_bytes()
}
