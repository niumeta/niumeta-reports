//! Rust ↔ Solidity parity for the keccak preimages the contract recomputes
//! (`anchorCommitOf`, `leafHashOf`, `_hashPair`, `_depth`) and the PV layout constants.
//! Constants are read from `NiuMetaBatchAtm.sol` source text (read-only), not retyped.

use niumeta_zk_eth_batch::abi::*;
use niumeta_zk_eth_batch::{EXPERT_EXIT_UNBONDING_BLOCKS, MAX_LEAVES, MAX_SHARD_ID};

const SOL_PATH: &str = concat!(
    env!("CARGO_MANIFEST_DIR"),
    "/../../../../contracts/src/Ethereum/NiuMetaBatchAtm.sol"
);

fn sol() -> String {
    std::fs::read_to_string(SOL_PATH).expect("read NiuMetaBatchAtm.sol")
}

/// Since the atm split (9206df0e8) the leaf hash and Merkle opening live in the PV codec.
const SOL_PV_PATH: &str = concat!(
    env!("CARGO_MANIFEST_DIR"),
    "/../../../../contracts/src/Ethereum/NiuMetaBatchAtmPv.sol"
);

fn sol_pv() -> String {
    std::fs::read_to_string(SOL_PV_PATH).expect("read NiuMetaBatchAtmPv.sol")
}

/// `bytes32 public constant NAME = keccak256("...");` → the string literal.
fn tag_literal(src: &str, name: &str) -> String {
    let needle = format!("constant {name} = keccak256(\"");
    let i = src.find(&needle).unwrap_or_else(|| panic!("constant {name} not found"));
    let rest = &src[i + needle.len()..];
    rest[..rest.find('"').unwrap()].to_string()
}

fn const_value(src: &str, name: &str) -> String {
    let needle = format!(" {name} = ");
    let i = src.find(&needle).unwrap_or_else(|| panic!("constant {name} not found"));
    let rest = &src[i + needle.len()..];
    rest[..rest.find(';').unwrap()].trim().to_string()
}

/// Remove all whitespace (the contract formats long `abi.encode(...)` over several lines).
fn nows(s: &str) -> String {
    s.chars().filter(|c| !c.is_whitespace()).collect()
}

#[test]
fn tag_strings_match_contract() {
    let s = sol();
    assert_eq!(tag_literal(&s, "BATCH_PV_TAG").as_bytes(), BATCH_PV_TAG_STR);
    assert_eq!(tag_literal(&s, "KEEPALIVE_PV_TAG").as_bytes(), KEEPALIVE_PV_TAG_STR);
    assert_eq!(tag_literal(&s, "ACTIVATE_PV_TAG").as_bytes(), ACTIVATE_PV_TAG_STR);
    assert_eq!(tag_literal(&s, "ANCHOR_COMMIT_TAG").as_bytes(), ANCHOR_COMMIT_TAG_STR);
    assert_eq!(tag_literal(&s, "LEAF_TAG").as_bytes(), LEAF_TAG_STR);
    assert_eq!(tag_literal(&s, "POLICY_TAG").as_bytes(), POLICY_TAG_STR);
}

#[test]
fn layout_constants_match_contract() {
    let s = sol();
    assert_eq!(const_value(&s, "BATCH_PV_LEN"), format!("{} * 32", BATCH_PV_WORDS));
    assert_eq!(const_value(&s, "ACTIVATE_PV_LEN"), format!("{} * 32", ACTIVATE_PV_WORDS));
    assert_eq!(const_value(&s, "KA_HEADER_WORDS"), KA_HEADER_WORDS.to_string());
    // §10.4 in-place amendment (52a95c3b7): 12 words / keep-alive entry, in the atm and the codec.
    assert_eq!(const_value(&s, "KA_ENTRY_WORDS"), KA_ENTRY_WORDS.to_string());
    assert_eq!(const_value(&sol_pv(), "KA_ENTRY_WORDS"), KA_ENTRY_WORDS.to_string());
    assert_eq!(const_value(&sol_pv(), "KA_HEADER_WORDS"), KA_HEADER_WORDS.to_string());
}

#[test]
fn stable_constants_match_contract() {
    let s = sol();
    assert_eq!(const_value(&s, "MAX_SHARD_ID"), MAX_SHARD_ID.to_string());
    assert_eq!(const_value(&s, "MAX_LEAVES"), MAX_LEAVES.to_string());
    assert_eq!(
        const_value(&s, "EXPERT_EXIT_UNBONDING_BLOCKS").replace('_', ""),
        EXPERT_EXIT_UNBONDING_BLOCKS.to_string()
    );
}

#[test]
fn preimage_field_order_matches_contract() {
    let s = nows(&sol());
    assert!(s.contains(&nows(
        "abi.encode(ANCHOR_COMMIT_TAG, networkId, shard, e.epoch, e.committeeRoot, e.pkRoot, e.startHeight, e.startTime)"
    )), "anchorCommitOf preimage");
    assert!(s.contains(&nows(
        "struct Endpoint { uint64 epoch; bytes32 committeeRoot; bytes32 pkRoot; uint64 startHeight; uint64 startTime; }"
    ).replace("//", "")) || {
        // fields carry trailing comments in the contract; check order field by field
        let i = s.find("structEndpoint{").expect("struct Endpoint");
        let body = &s[i..i + s[i..].find('}').unwrap()];
        let order = ["uint64epoch;", "bytes32committeeRoot;", "bytes32pkRoot;", "uint64startHeight;", "uint64startTime;"];
        let pos: Vec<usize> = order.iter().map(|f| body.find(f).unwrap_or_else(|| panic!("Endpoint field {f}"))).collect();
        pos.windows(2).all(|w| w[0] < w[1])
    }, "Endpoint field order");
    assert!(s.contains("uint64claimNotAfter;"));
    assert!(s.contains(&nows("abi.encode( POLICY_TAG, uint64(block.timestamp), p.minWithdrawal, p.hourlyCapInitial, p.hourlyCapStep, p.hourlyCapFinal, CLAIM_WINDOW")), "policy digest preimage order");

    // Leaf hash + Merkle opening (NiuMetaBatchAtmPv._checkPath): same tag literal as the atm,
    // 9-word preimage in §10.6 order, index bit i = 0 ⇒ (h, sib) — the rule of keccak_root_from_path.
    let p = sol_pv();
    assert_eq!(tag_literal(&p, "LEAF_TAG").as_bytes(), LEAF_TAG_STR);
    let p = nows(&p);
    assert!(p.contains(&nows(
        "abi.encode(LEAF_TAG, m.shard, m.batchSeq, leaf.index, leaf.withdrawalId, leaf.recipient, leaf.amount, leaf.maxFee, leaf.claimNotAfter)"
    )), "leafHashOf preimage (pv codec)");
    assert!(p.contains(&nows(
        "switch and(shr(i, idx), 1) case 0 { mstore(0x00, h) mstore(0x20, sib) } default { mstore(0x00, sib) mstore(0x20, h) } h := keccak256(0x00, 0x40)"
    )), "Merkle path rule (pv codec)");
}

#[test]
fn keccak_known_vectors() {
    // keccak256("") and keccak256("abc") (Ethereum Keccak, not SHA3-256).
    assert_eq!(hex(&keccak256(b"")), "c5d2460186f7233c927e7db2dcc703c0e500b653ca82273b7bfad8045d85a470");
    assert_eq!(hex(&keccak256(b"abc")), "4e03657aea45a94fc7d47ba826c8d667c0d1e6e33a64a036ec44f58fa12d6c45");
}

fn wu(v: u128) -> [u8; 32] {
    let mut w = [0u8; 32];
    w[16..].copy_from_slice(&v.to_be_bytes());
    w
}

#[test]
fn preimage_lengths_and_packing() {
    let net = [0x11u8; 32];
    let e = Endpoint { epoch: 0x0102, committee_root: [0x22; 32], pk_root: [0x23; 32], start_height: 0x0304, start_time: 0x0506 };
    let mut pre = Vec::new();
    pre.extend_from_slice(&keccak256(b"NiuMeta_EthWithdrawAnchor_v2"));
    pre.extend_from_slice(&net);
    pre.extend_from_slice(&wu(7));
    pre.extend_from_slice(&wu(0x0102));
    pre.extend_from_slice(&[0x22; 32]);
    pre.extend_from_slice(&[0x23; 32]);
    pre.extend_from_slice(&wu(0x0304));
    pre.extend_from_slice(&wu(0x0506));
    assert_eq!(pre.len(), 256);
    assert_eq!(anchor_commit(&net, 7, &e), keccak256(&pre));

    let l = ContractLeaf { index: 5, withdrawal_id: [0x33; 32], recipient: [0x44; 20], amount: u128::MAX, max_fee: 9, claim_not_after: 0x0a0b0c };
    let mut pre = Vec::new();
    pre.extend_from_slice(&keccak256(b"NiuMeta_EthWithdrawLeaf_v2"));
    pre.extend_from_slice(&wu(7));
    pre.extend_from_slice(&wu(8));
    pre.extend_from_slice(&wu(5));
    pre.extend_from_slice(&[0x33; 32]);
    let mut w = [0u8; 32]; w[12..].copy_from_slice(&[0x44; 20]); pre.extend_from_slice(&w);
    pre.extend_from_slice(&wu(u128::MAX));
    pre.extend_from_slice(&wu(9));
    pre.extend_from_slice(&wu(0x0a0b0c));
    assert_eq!(pre.len(), 288);
    assert_eq!(leaf_hash(7, 8, &l), keccak256(&pre));

    let p = LeafPolicy { deployed_at: 1_800_000_000, min_withdrawal: 10_000_000, hourly_cap_initial: 20_000_000_000,
        hourly_cap_step: 1_000_000_000, hourly_cap_final: 200_000_000_000, claim_window: 2_592_000 };
    let mut pre = Vec::new();
    pre.extend_from_slice(&keccak256(b"NiuMeta_EthLeafPolicy_v1"));
    for v in [p.deployed_at, p.min_withdrawal, p.hourly_cap_initial, p.hourly_cap_step, p.hourly_cap_final, p.claim_window] {
        pre.extend_from_slice(&wu(v as u128));
    }
    assert_eq!(pre.len(), 224);
    assert_eq!(p.digest(), keccak256(&pre));
}

/// C-8: hourly curve 20k + 1k/day → 200k; per-leaf cap = hourlyCapOf(d − 1), day 0 = initial.
#[test]
fn leaf_cap_follows_c8_curve() {
    let t0 = 1_800_000_000u64;
    let p = LeafPolicy { deployed_at: t0, min_withdrawal: 10_000_000, hourly_cap_initial: 20_000_000_000,
        hourly_cap_step: 1_000_000_000, hourly_cap_final: 200_000_000_000, claim_window: 2_592_000 };
    let day = 86_400u64;
    assert_eq!(p.leaf_cap(t0 - 1), 20_000_000_000); // before deployment
    assert_eq!(p.leaf_cap(t0), 20_000_000_000); // d = 0
    assert_eq!(p.leaf_cap(t0 + day - 1), 20_000_000_000);
    assert_eq!(p.leaf_cap(t0 + day), 20_000_000_000); // d = 1 ⇒ cap(0)
    assert_eq!(p.leaf_cap(t0 + 2 * day), 21_000_000_000); // d = 2 ⇒ cap(1)
    assert_eq!(p.leaf_cap(t0 + 181 * day), 200_000_000_000); // d−1 = 180 ⇒ final
    assert_eq!(p.leaf_cap(t0 + 100_000 * day), 200_000_000_000);
    assert_eq!(p.leaf_cap(u64::MAX), 200_000_000_000);
}

/// §10.2: pk_root = keccak Merkle root (width 256, zero pad) over keccak(EIP-2537 key).
#[test]
fn pk_root_width_256_and_paths() {
    let keys: Vec<[u8; 128]> = (0..129u32).map(|i| { let mut k = [0u8; 128]; k[16..20].copy_from_slice(&i.to_be_bytes()); k[127] = 1; k }).collect();
    let r = pk_root(&keys);
    for i in [0usize, 1, 64, 127, 128] {
        let p = pk_path(&keys, i);
        assert_eq!(p.len(), 8);
        assert_eq!(keccak_root_from_path(&keccak256(&keys[i]), i as u32, &p), r);
    }
    // a padding slot (index 129) holds bytes32(0)
    let p = pk_path(&keys, 128);
    assert_eq!(p[0], [0u8; 32]);
    let u = { let mut u = [0u8; 96]; u[47] = 5; u[95] = 6; u };
    let e = eip2537_g1_from_uncompressed(&u);
    assert_eq!(&e[..16], &[0u8; 16]); assert_eq!(e[63], 5); assert_eq!(&e[64..80], &[0u8; 16]); assert_eq!(e[127], 6);
}

#[test]
#[should_panic(expected = "flag bits")]
fn eip2537_rejects_flagged_point() {
    let mut u = [0u8; 96];
    u[0] = 0x40; // infinity flag
    eip2537_g1_from_uncompressed(&u);
}

#[test]
fn merkle_root_matches_contract_path_rule() {
    for n in [1usize, 2, 3, 5, 8, 10, 50, 129] {
        let leaves: Vec<[u8; 32]> = (0..n).map(|i| keccak256(&(i as u64).to_le_bytes())).collect();
        let root = keccak_merkle_root(&leaves);
        assert_eq!(merkle_depth(n), (n as f64).log2().ceil() as usize);
        for i in 0..n {
            let p = keccak_merkle_path(&leaves, i);
            assert_eq!(p.len(), merkle_depth(n));
            assert_eq!(keccak_root_from_path(&leaves[i], i as u32, &p), root, "n={n} i={i}");
        }
        if n == 1 {
            assert_eq!(root, leaves[0]);
        }
    }
}

#[test]
fn pv_v3_lengths_and_word_positions() {
    let end = Endpoint { epoch: 4, committee_root: [5; 32], pk_root: [0x55; 32], start_height: 6, start_time: 7 };
    let st = StatusOut { sealed_total: u128::MAX - 1, flags: 1, height: 0x0c0d, time: 0x0e0f };
    let pv = BatchPv {
        chain_id: 1, network_id_word: [1; 32], atm: [2; 20], shard: 39, batch_seq: u64::MAX,
        prev_anchor: [3; 32], prev_start_height: 0x0a0b, end,
        leaf_root: [8; 32], leaf_count: 4096, total_amount: 10, fee_recipient: [0; 20],
        status: st, policy_digest: [0x99; 32],
    };
    let b = encode_batch_pv(&pv);
    assert_eq!(b.len(), 736);
    let w = |i: usize| b[i * 32..(i + 1) * 32].to_vec();
    assert_eq!(w(0), keccak256(b"NiuMeta_EthWithdrawBatch_v3"));
    assert_eq!(&w(1)[30..], &[0x03, 0x01]);
    assert_eq!(&w(1)[..30], &[0u8; 30]);
    assert_eq!(w(2), wu(1));
    assert_eq!(&w(4)[12..], &[2u8; 20]);
    assert_eq!(w(5), wu(39));
    assert_eq!(&w(6)[24..], &[0xFF; 8]);
    assert_eq!(w(7), [3u8; 32]);
    assert_eq!(w(8), wu(0x0a0b));
    assert_eq!(w(9), wu(4));
    assert_eq!(w(10), [5u8; 32]);
    assert_eq!(w(11), [0x55u8; 32]);
    assert_eq!(w(12), wu(6));
    assert_eq!(w(13), wu(7));
    assert_eq!(w(14), [8u8; 32]);
    assert_eq!(w(15), wu(4096));
    assert_eq!(w(16), wu(10));
    assert_eq!(w(17), [0u8; 32]);
    assert_eq!(w(18), wu(u128::MAX - 1));
    assert_eq!(w(19), wu(1));
    assert_eq!(w(20), wu(0x0c0d));
    assert_eq!(w(21), wu(0x0e0f));
    assert_eq!(w(22), [0x99u8; 32]);

    let e1 = KeepAliveEntry { shard: 2, prev_anchor: [0x31; 32], prev_start_height: 11, end, status: st, committee_unchanged: true };
    let e2 = KeepAliveEntry { shard: 5, committee_unchanged: false, ..e1.clone() };
    let k = encode_keepalive_pv(1, &[1; 32], &[2; 20], &[e1, e2]);
    assert_eq!(k.len(), (6 + 2 * 12) * 32);
    let w = |i: usize| k[i * 32..(i + 1) * 32].to_vec();
    assert_eq!(w(0), keccak256(b"NiuMeta_EthAnchorKeepAlive_v3"));
    assert_eq!(&w(1)[30..], &[0x03, 0x02]);
    assert_eq!(w(5), wu(2));
    for (base, shard, unch) in [(6usize, 2u128, 1u128), (18, 5, 0)] {
        assert_eq!(w(base), wu(shard));
        assert_eq!(w(base + 1), [0x31u8; 32]);
        assert_eq!(w(base + 2), wu(11));
        assert_eq!(w(base + 3), wu(4));
        assert_eq!(w(base + 4), [5u8; 32]);
        assert_eq!(w(base + 5), [0x55u8; 32]);
        assert_eq!(w(base + 6), wu(6));
        assert_eq!(w(base + 7), wu(7));
        assert_eq!(w(base + 8), wu(u128::MAX - 1));
        assert_eq!(w(base + 9), wu(1));
        assert_eq!(w(base + 10), wu(0x0e0f));
        assert_eq!(w(base + 11), wu(unch));
    }

    let a = encode_activate_pv(&ActivatePv { chain_id: 1, network_id_word: [1; 32], atm: [2; 20], sponsor_shard: 0,
        sponsor_prev_anchor: [0x41; 32], sponsor_prev_start_height: 12, shard: 9, end });
    assert_eq!(a.len(), 448);
    let w = |i: usize| a[i * 32..(i + 1) * 32].to_vec();
    assert_eq!(w(0), keccak256(b"NiuMeta_EthShardActivate_v2"));
    assert_eq!(&w(1)[30..], &[0x03, 0x03]);
    assert_eq!(w(5), wu(0));
    assert_eq!(w(6), [0x41u8; 32]);
    assert_eq!(w(7), wu(12));
    assert_eq!(w(8), wu(9));
    assert_eq!(w(9), wu(4));
    assert_eq!(w(10), [5u8; 32]);
    assert_eq!(w(11), [0x55u8; 32]);
    assert_eq!(w(12), wu(6));
    assert_eq!(w(13), wu(7));
}

fn hex(b: &[u8]) -> String {
    b.iter().map(|x| format!("{x:02x}")).collect()
}

/// E-4 (user ruling 2026-11-08): `network_id = keccak256(abi.encodePacked("NiuMeta", genesis_hash))`.
/// Known vectors: genesis_hash = 0x42×32 (the golden-fixture genesis) and 0x00..01.
/// The expected words were computed independently with `cast keccak 0x4e69754d657461‖gh`.
#[test]
fn network_id_is_keccak_of_niumeta_prefix_and_genesis_hash() {
    let gh = [0x42u8; 32];
    let mut pre = b"NiuMeta".to_vec();
    pre.extend_from_slice(&gh);
    assert_eq!(pre.len(), 39);
    assert_eq!(network_id_from_genesis(&gh), keccak256(&pre));
    assert_eq!(
        hex(&network_id_from_genesis(&gh)),
        "01d5f4e83991c1c3990ae4b81d5bed01c5f1c9e47cf5aa2bb255349b4bd66b89"
    );
    let mut gh1 = [0u8; 32];
    gh1[31] = 1;
    assert_ne!(network_id_from_genesis(&gh1), network_id_from_genesis(&gh));
    assert_eq!(hex(&network_id_from_genesis(&gh1)), "56c3bfc35cb4f4d0ad6d68c191b793d75e4b71f8514c5ea9939a9f8519170b1e");
}
