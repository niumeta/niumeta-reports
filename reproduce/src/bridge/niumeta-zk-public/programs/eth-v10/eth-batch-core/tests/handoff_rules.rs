//! Host tests of the pure hand-off / leaf rules (the zkVM negative cases are in the host tool).
use niumeta_zk_eth_batch::abi::{Endpoint, LeafPolicy};
use niumeta_zk_eth_batch::handoff::{check_span, check_transition, ActivationLeaf, HandoffLeaf};
use niumeta_zk_eth_batch::leaf::{EthEgressLeaf, StatusLeaf};

fn ep(epoch: u64, root: u8, h: u64, t: u64) -> Endpoint {
    Endpoint { epoch, committee_root: [root; 32], pk_root: [0; 32], start_height: h, start_time: t }
}
fn cur() -> Endpoint { ep(10, 1, 1000, 5000) }
fn leaf() -> HandoffLeaf { HandoffLeaf { shard: 3, from_epoch: 10, from_root: [1; 32], to: ep(11, 2, 2000, 6000) } }

#[test]
fn ok_transition_and_roundtrip() {
    let l = leaf();
    assert_eq!(HandoffLeaf::parse_strict(&l.encode()), l);
    assert_eq!(check_transition(3, &cur(), &l), l.to);
}
/// G-5: a static committee hands off to itself (only epoch / height / time advance).
#[test]
fn same_root_handoff_allowed() {
    let mut l = leaf();
    l.to.committee_root = [1; 32];
    assert_eq!(check_transition(3, &cur(), &l).committee_root, [1; 32]);
}
#[test] #[should_panic(expected = "epoch must strictly increase")]
fn same_root_still_needs_epoch_increase() { let mut l = leaf(); l.to.committee_root = [1; 32]; l.to.epoch = 10; check_transition(3, &cur(), &l); }
#[test] #[should_panic(expected = "start height")]
fn same_root_still_needs_height_increase() { let mut l = leaf(); l.to.committee_root = [1; 32]; l.to.start_height = 1000; check_transition(3, &cur(), &l); }
#[test] #[should_panic(expected = "from_root")]
fn broken_chain() { let mut l = leaf(); l.from_root = [9; 32]; check_transition(3, &cur(), &l); }
#[test] #[should_panic(expected = "from_epoch")]
fn skipped_epoch_source() { let mut l = leaf(); l.from_epoch = 9; check_transition(3, &cur(), &l); }
#[test] #[should_panic(expected = "epoch must strictly increase")]
fn epoch_not_increasing() { let mut l = leaf(); l.to.epoch = 10; check_transition(3, &cur(), &l); }
#[test] #[should_panic(expected = "start height")]
fn height_not_increasing() { let mut l = leaf(); l.to.start_height = 1000; check_transition(3, &cur(), &l); }
#[test] #[should_panic(expected = "start time")]
fn time_goes_back() { let mut l = leaf(); l.to.start_time = 4999; check_transition(3, &cur(), &l); }
#[test] #[should_panic(expected = "zero new root")]
fn zero_root() { let mut l = leaf(); l.to.committee_root = [0; 32]; check_transition(3, &cur(), &l); }
#[test] #[should_panic(expected = "shard")]
fn wrong_shard() { check_transition(4, &cur(), &leaf()); }
#[test]
fn span_boundary() { let a = cur(); check_span(&a, &Endpoint { start_height: 1000 + 201_600, ..a }); }
#[test] #[should_panic(expected = "span")]
fn span_exceeded() { let a = cur(); check_span(&a, &Endpoint { start_height: 1000 + 201_601, ..a }); }

fn pol() -> LeafPolicy {
    LeafPolicy { deployed_at: 1_000_000, min_withdrawal: 10, hourly_cap_initial: 1_000, hourly_cap_step: 100, hourly_cap_final: 2_000, claim_window: 30 * 86_400 }
}
fn eleaf(amount: u64, fee: u64, cna: u64) -> EthEgressLeaf {
    EthEgressLeaf { egress_outbox_id: [7; 32], recipient: [8; 20], amount_usdc6: amount, max_fee_usdc6: fee, claim_not_after: cna }
}
const NOW: u64 = 1_000_000 + 3 * 86_400; // d = 3 ⇒ cap(2) = 1200

#[test]
fn eth_leaf_roundtrip_and_policy_ok() {
    let l = eleaf(1_200, 9, NOW + 30 * 86_400);
    let e = l.encode();
    assert_eq!(e.len(), 78);
    assert_eq!(EthEgressLeaf::parse_strict(&e), l);
    l.check_policy(&pol(), NOW);
    eleaf(10, 9, NOW + 1).check_policy(&pol(), NOW);
}
#[test] #[should_panic(expected = "max_fee")]
fn eth_leaf_fee_not_below_amount() { EthEgressLeaf::parse_strict(&eleaf(10, 10, 1).encode()); }
#[test] #[should_panic(expected = "durable_head_sealed")]
fn eth_leaf_unsealed() { let mut e = eleaf(10, 1, 1).encode(); e[77] = 0; EthEgressLeaf::parse_strict(&e); }
#[test] #[should_panic(expected = "bad version")]
fn eth_leaf_v1_rejected() { let mut e = eleaf(10, 1, 1).encode(); e[0] = 1; EthEgressLeaf::parse_strict(&e); }
#[test] #[should_panic(expected = "below min")]
fn eth_leaf_below_min() { eleaf(9, 1, NOW + 1).check_policy(&pol(), NOW); }
#[test] #[should_panic(expected = "above hourlyCapOf")]
fn eth_leaf_above_cap() { eleaf(1_201, 1, NOW + 1).check_policy(&pol(), NOW); }
#[test] #[should_panic(expected = "expired")]
fn eth_leaf_expired() { eleaf(100, 1, NOW).check_policy(&pol(), NOW); }
#[test] #[should_panic(expected = "beyond claim window")]
fn eth_leaf_far_future() { eleaf(100, 1, NOW + 30 * 86_400 + 1).check_policy(&pol(), NOW); }

#[test]
fn status_leaf_roundtrip() {
    let s = StatusLeaf { shard: 3, height: 99, time: 1234, sealed_total: 1 << 100, flags: 1 };
    let e = s.encode();
    assert_eq!(e.len(), 36);
    assert_eq!(StatusLeaf::parse_strict(&e), s);
}
#[test] #[should_panic(expected = "reserved flag")]
fn status_leaf_reserved_bits() { let mut e = StatusLeaf { shard: 3, height: 99, time: 1, sealed_total: 0, flags: 0 }.encode(); e[35] = 2; StatusLeaf::parse_strict(&e); }
#[test] #[should_panic(expected = "zero time")]
fn status_leaf_zero_time() { StatusLeaf::parse_strict(&StatusLeaf { shard: 3, height: 99, time: 0, sealed_total: 0, flags: 0 }.encode()); }

#[test]
fn activation_leaf_roundtrip() {
    let a = ActivationLeaf { new_shard: 5, sponsor_shard: 0, to: ep(7, 9, 100, 200) };
    let e = a.encode();
    assert_eq!(e.len(), 61);
    assert_eq!(ActivationLeaf::parse_strict(&e, 0), a);
}
#[test] #[should_panic(expected = "self-sponsor")]
fn activation_self() { ActivationLeaf::parse_strict(&ActivationLeaf { new_shard: 0, sponsor_shard: 0, to: ep(7, 9, 1, 2) }.encode(), 0); }
#[test] #[should_panic(expected = "sponsor shard mismatch")]
fn activation_wrong_sponsor() { ActivationLeaf::parse_strict(&ActivationLeaf { new_shard: 5, sponsor_shard: 1, to: ep(7, 9, 1, 2) }.encode(), 0); }
#[test] #[should_panic(expected = "out of range")]
fn activation_range() { ActivationLeaf::parse_strict(&ActivationLeaf { new_shard: 40, sponsor_shard: 0, to: ep(7, 9, 1, 2) }.encode(), 0); }
