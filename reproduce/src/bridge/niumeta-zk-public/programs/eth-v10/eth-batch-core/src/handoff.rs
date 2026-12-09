//! Committee hand-off leaf and endpoint transition rules.
//!
//! One hop = committee `cur` (epoch e, root R) bridge-witness-signs (99/129, epoch_index = e)
//! a NiuMeta block header whose root commits this leaf. Same signing path as the 6.2.3
//! `withdrawal-rotation` guest (bridge attestation over the header + leaf inclusion + incoming
//! committee canonical / PoP / root), but the leaf carries what the Ethereum anchor needs
//! (`NiuMetaBatchAtm.Endpoint`: epoch, root, start height, start time).
//!
//! **Proposal — NiuMeta side must emit byte-identical leaves** (P2):
//!
//! ```text
//! version (1) = 0x01 ‖ shard (2 LE) ‖ from_epoch (8 LE) ‖ from_root (32)
//! ‖ to_epoch (8 LE) ‖ to_root (32) ‖ to_start_height (8 LE) ‖ to_start_time (8 LE, unix s)
//! ```
//! = 99 bytes; key = `blake3("NiuMeta_EthCommitteeHandoff_v1" ‖ shard LE ‖ to_epoch LE)`.
//!
//! Shard-activation leaf (C-5, P3-A §10.5), same carrier as the hand-off leaf (61 B):
//! `0x01 ‖ new_shard (2 LE) ‖ sponsor_shard (2 LE) ‖ epoch (8 LE) ‖ committee_root (32)
//! ‖ start_height (8 LE) ‖ start_time (8 LE)`, key = `blake3("NiuMeta_EthShardActivate_v1" ‖ new_shard LE)`.

use crate::abi::Endpoint;
use crate::EXPERT_EXIT_UNBONDING_BLOCKS;

pub const HANDOFF_LEAF_VERSION: u8 = 0x01;
pub const HANDOFF_LEAF_LEN: usize = 99;
pub const HANDOFF_LEAF_KEY_PREFIX: &[u8] = b"NiuMeta_EthCommitteeHandoff_v1";

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct HandoffLeaf {
    pub shard: u16,
    pub from_epoch: u64,
    pub from_root: [u8; 32],
    pub to: Endpoint,
}

impl HandoffLeaf {
    pub fn encode(&self) -> [u8; HANDOFF_LEAF_LEN] {
        let mut o = [0u8; HANDOFF_LEAF_LEN];
        o[0] = HANDOFF_LEAF_VERSION;
        o[1..3].copy_from_slice(&self.shard.to_le_bytes());
        o[3..11].copy_from_slice(&self.from_epoch.to_le_bytes());
        o[11..43].copy_from_slice(&self.from_root);
        o[43..51].copy_from_slice(&self.to.epoch.to_le_bytes());
        o[51..83].copy_from_slice(&self.to.committee_root);
        o[83..91].copy_from_slice(&self.to.start_height.to_le_bytes());
        o[91..99].copy_from_slice(&self.to.start_time.to_le_bytes());
        o
    }

    pub fn parse_strict(d: &[u8]) -> Self {
        assert_eq!(d.len(), HANDOFF_LEAF_LEN, "handoff leaf: bad length");
        assert_eq!(d[0], HANDOFF_LEAF_VERSION, "handoff leaf: bad version");
        let u64le = |r: core::ops::Range<usize>| u64::from_le_bytes(d[r].try_into().unwrap());
        let mut from_root = [0u8; 32];
        from_root.copy_from_slice(&d[11..43]);
        let mut to_root = [0u8; 32];
        to_root.copy_from_slice(&d[51..83]);
        HandoffLeaf {
            shard: u16::from_le_bytes([d[1], d[2]]),
            from_epoch: u64le(3..11),
            from_root,
            to: Endpoint {
                epoch: u64le(43..51),
                committee_root: to_root,
                pk_root: [0u8; 32],
                start_height: u64le(83..91),
                start_time: u64le(91..99),
            },
        }
    }

    pub fn key(&self) -> [u8; 32] {
        handoff_leaf_key(self.shard, self.to.epoch)
    }
}

pub fn handoff_leaf_key(shard: u16, to_epoch: u64) -> [u8; 32] {
    let mut h = blake3::Hasher::new();
    h.update(HANDOFF_LEAF_KEY_PREFIX);
    h.update(&shard.to_le_bytes());
    h.update(&to_epoch.to_le_bytes());
    *h.finalize().as_bytes()
}

/// Validate one hop `cur → leaf.to` (panics on violation) and return the new endpoint.
///
/// Epoch strictly increasing, root non-zero, start height strictly increasing, start time
/// non-decreasing and non-zero; leaf must name this shard and the current committee.
///
/// G-5 (P3-A §10.9): `to_root == from_root` is ALLOWED (a static committee hands off to itself,
/// advancing only epoch / start height / start time); before v3 it was rejected, which made a
/// static committee unable to keep its anchor alive (bridge self-locks ~13 d after deploy).
/// Every other rule is unchanged; the incoming committee is still re-read with PoP by the caller.
pub fn check_transition(shard: u16, cur: &Endpoint, leaf: &HandoffLeaf) -> Endpoint {
    assert_eq!(leaf.shard, shard, "handoff: leaf shard mismatch");
    assert_eq!(leaf.from_epoch, cur.epoch, "handoff: from_epoch != current epoch");
    assert_eq!(leaf.from_root, cur.committee_root, "handoff: from_root != current root");
    let n = leaf.to;
    assert!(n.epoch > cur.epoch, "handoff: epoch must strictly increase");
    assert_ne!(n.committee_root, [0u8; 32], "handoff: zero new root");
    assert!(n.start_height > cur.start_height, "handoff: start height must strictly increase");
    assert_ne!(n.start_time, 0, "handoff: zero start time");
    assert!(n.start_time >= cur.start_time, "handoff: start time must not go back");
    n
}

/// Chain span rule (P1-B open question 11, same bound as `_requireParentWithinUnbonding`):
/// `end.start_height − start.start_height ≤ EXPERT_EXIT_UNBONDING_BLOCKS`.
pub fn check_span(start: &Endpoint, end: &Endpoint) {
    assert!(end.start_height >= start.start_height, "handoff chain: height went back");
    assert!(
        end.start_height - start.start_height <= EXPERT_EXIT_UNBONDING_BLOCKS,
        "handoff chain: height span exceeds unbonding (201600 blocks)"
    );
}

pub const ACTIVATION_LEAF_VERSION: u8 = 0x01;
pub const ACTIVATION_LEAF_LEN: usize = 61;
pub const ACTIVATION_LEAF_KEY_PREFIX: &[u8] = b"NiuMeta_EthShardActivate_v1";

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct ActivationLeaf {
    pub new_shard: u16,
    pub sponsor_shard: u16,
    /// Initial endpoint of the new shard (`pk_root` zero; filled by the guest).
    pub to: Endpoint,
}

impl ActivationLeaf {
    pub fn encode(&self) -> [u8; ACTIVATION_LEAF_LEN] {
        let mut o = [0u8; ACTIVATION_LEAF_LEN];
        o[0] = ACTIVATION_LEAF_VERSION;
        o[1..3].copy_from_slice(&self.new_shard.to_le_bytes());
        o[3..5].copy_from_slice(&self.sponsor_shard.to_le_bytes());
        o[5..13].copy_from_slice(&self.to.epoch.to_le_bytes());
        o[13..45].copy_from_slice(&self.to.committee_root);
        o[45..53].copy_from_slice(&self.to.start_height.to_le_bytes());
        o[53..61].copy_from_slice(&self.to.start_time.to_le_bytes());
        o
    }

    /// Strict parse + rules (panics): version, `new_shard ≤ 39`, `new_shard ≠ sponsor_shard`,
    /// `sponsor_shard == sponsor`, root non-zero, start time non-zero.
    pub fn parse_strict(d: &[u8], sponsor: u16) -> Self {
        assert_eq!(d.len(), ACTIVATION_LEAF_LEN, "activation leaf: bad length");
        assert_eq!(d[0], ACTIVATION_LEAF_VERSION, "activation leaf: bad version");
        let u64le = |r: core::ops::Range<usize>| u64::from_le_bytes(d[r].try_into().unwrap());
        let mut root = [0u8; 32];
        root.copy_from_slice(&d[13..45]);
        let l = ActivationLeaf {
            new_shard: u16::from_le_bytes([d[1], d[2]]),
            sponsor_shard: u16::from_le_bytes([d[3], d[4]]),
            to: Endpoint {
                epoch: u64le(5..13),
                committee_root: root,
                pk_root: [0u8; 32],
                start_height: u64le(45..53),
                start_time: u64le(53..61),
            },
        };
        assert!(l.new_shard <= crate::MAX_SHARD_ID, "activation leaf: new shard out of range");
        assert_ne!(l.new_shard, l.sponsor_shard, "activation leaf: self-sponsor");
        assert_eq!(l.sponsor_shard, sponsor, "activation leaf: sponsor shard mismatch");
        assert_ne!(l.to.committee_root, [0u8; 32], "activation leaf: zero root");
        assert_ne!(l.to.start_time, 0, "activation leaf: zero start time");
        l
    }

    pub fn key(&self) -> [u8; 32] {
        activation_leaf_key(self.new_shard)
    }
}

pub fn activation_leaf_key(new_shard: u16) -> [u8; 32] {
    let mut h = blake3::Hasher::new();
    h.update(ACTIVATION_LEAF_KEY_PREFIX);
    h.update(&new_shard.to_le_bytes());
    *h.finalize().as_bytes()
}
