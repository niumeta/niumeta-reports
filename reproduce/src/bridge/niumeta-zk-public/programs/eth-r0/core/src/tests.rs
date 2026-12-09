//! Host-side unit tests: encoders (known vectors, word positions) and the rule set run with a
//! mock BLS (signatures / PoPs always valid; "decompression" = deterministic expansion).

use super::*;

struct MockBls;
impl Bls for MockBls {
    fn g1_on_curve_uncompressed(pk: &Key) -> Option<[u8; 96]> {
        let mut u = [0u8; 96];
        u[..48].copy_from_slice(pk);
        u[48..].copy_from_slice(pk);
        u[95] ^= 0x5A;
        Some(u)
    }
    fn verify_bridge_aggregate(_: &[Key], _: &[u8], _: &[u8; 96]) -> bool {
        true
    }
    fn verify_pop(_: &Key, _: &B32, _: &[u8; 96]) -> bool {
        true
    }
}

fn hex(s: &str) -> Vec<u8> {
    (0..s.len()).step_by(2).map(|i| u8::from_str_radix(&s[i..i + 2], 16).unwrap()).collect()
}
fn word(pv: &[u8], i: usize) -> B32 {
    b32(&pv[i * 32..i * 32 + 32])
}

#[test]
fn keccak_known_vectors() {
    assert_eq!(keccak(b"").to_vec(), hex("c5d2460186f7233c927e7db2dcc703c0e500b653ca82273b7bfad8045d85a470"));
    assert_eq!(keccak(b"abc").to_vec(), hex("4e03657aea45a94fc7d47ba826c8d667c0d1e6e33a64a036ec44f58fa12d6c45"));
}

#[test]
fn network_id_vector() {
    assert_eq!(
        network_id(&[0x42; 32]).to_vec(),
        hex("01d5f4e83991c1c3990ae4b81d5bed01c5f1c9e47cf5aa2bb255349b4bd66b89")
    );
}

fn c8(deployed_at: u64) -> Policy {
    Policy {
        deployed_at,
        min_withdrawal: 10_000_000,
        cap_initial: 20_000_000_000,
        cap_step: 1_000_000_000,
        cap_final: 200_000_000_000,
        claim_window: 2_592_000,
    }
}

#[test]
fn policy_cap_curve() {
    let d0 = 1_800_000_000u64;
    let p = c8(d0);
    p.check().unwrap();
    assert_eq!(p.cap(d0 - 1), 20_000_000_000); // before deployment ⇒ d = 0
    assert_eq!(p.cap(d0), 20_000_000_000); // day 0
    assert_eq!(p.cap(d0 + SECS_PER_DAY - 1), 20_000_000_000);
    assert_eq!(p.cap(d0 + SECS_PER_DAY), 20_000_000_000); // day 1 ⇒ max(d−1,0) = 0
    assert_eq!(p.cap(d0 + 2 * SECS_PER_DAY), 21_000_000_000); // day 2
    assert_eq!(p.cap(d0 + 180 * SECS_PER_DAY), 199_000_000_000);
    assert_eq!(p.cap(d0 + 181 * SECS_PER_DAY), 200_000_000_000); // reaches final
    assert_eq!(p.cap(d0 + 1000 * SECS_PER_DAY), 200_000_000_000);
    assert_eq!(p.cap(u64::MAX), 200_000_000_000); // no overflow
    let mut bad = p;
    bad.cap_initial = bad.cap_final + 1;
    assert!(bad.check().is_err());
    let mut bad = p;
    bad.min_withdrawal = 0;
    assert!(bad.check().is_err());
    let mut bad = p;
    bad.claim_window = 0;
    assert!(bad.check().is_err());
    // digest = keccak of the 7-word preimage (uint64 / uint256 / … right-aligned)
    let mut pre = Vec::new();
    pre.extend_from_slice(&keccak(b"NiuMeta_EthLeafPolicy_v1"));
    for v in [d0, 10_000_000, 20_000_000_000, 1_000_000_000, 200_000_000_000, 2_592_000] {
        let mut w = [0u8; 32];
        w[24..].copy_from_slice(&v.to_be_bytes());
        pre.extend_from_slice(&w);
    }
    assert_eq!(pre.len(), 7 * 32);
    assert_eq!(p.digest(), keccak(&pre));
}

#[test]
fn leaf_root_shapes() {
    let a = [1u8; 32];
    let b = [2u8; 32];
    let c = [3u8; 32];
    let pair = |x: B32, y: B32| keccak(&[x, y].concat());
    assert_eq!(leaf_root(&[a]), a);
    assert_eq!(leaf_root(&[a, b]), pair(a, b));
    assert_eq!(leaf_root(&[a, b, c]), pair(pair(a, b), pair(c, [0; 32])));
}

#[test]
fn pk_root_shape() {
    let keys: Vec<[u8; 96]> = (0..COMMITTEE).map(|i| [i as u8; 96]).collect();
    let leaf = |k: &[u8; 96]| {
        let mut e = [0u8; 128];
        e[16..64].copy_from_slice(&k[..48]);
        e[80..].copy_from_slice(&k[48..]);
        keccak(&e)
    };
    let mut lvl: Vec<B32> = keys.iter().map(leaf).collect();
    lvl.resize(256, [0; 32]);
    for _ in 0..8 {
        lvl = lvl.chunks(2).map(|p| keccak(&[p[0], p[1]].concat())).collect();
    }
    assert_eq!(pk_root_from_uncompressed(&keys), lvl[0]);
}

#[test]
fn anchor_commit_preimage() {
    let net = [7u8; 32];
    let e = Endpoint { epoch: 5, committee_root: [8; 32], pk_root: [9; 32], start_height: 100, start_time: 1234 };
    let mut pre = Vec::new();
    pre.extend_from_slice(&keccak(b"NiuMeta_EthWithdrawAnchor_v2"));
    pre.extend_from_slice(&net);
    pre.extend_from_slice(&w_u64(3));
    pre.extend_from_slice(&w_u64(5));
    pre.extend_from_slice(&[8; 32]);
    pre.extend_from_slice(&[9; 32]);
    pre.extend_from_slice(&w_u64(100));
    pre.extend_from_slice(&w_u64(1234));
    assert_eq!(pre.len(), 8 * 32);
    assert_eq!(anchor_commit(&net, 3, &e), keccak(&pre));
}

// ------------------------------------------------------------------ witness builder

fn committee(seed: u8) -> Vec<Key> {
    (0..COMMITTEE)
        .map(|i| {
            let mut k = [0u8; 48];
            k[0] = 0x80 | seed;
            k[46..].copy_from_slice(&((i + 1) as u16).to_be_bytes());
            k
        })
        .collect()
}

fn header(height: u64, shard: u8, state_root: B32, burn: B32) -> Vec<u8> {
    let mut h = Vec::new();
    h.extend_from_slice(&height.to_le_bytes());
    h.extend_from_slice(&[0xAA; 32]); // parent
    h.extend_from_slice(&state_root);
    h.extend_from_slice(&[0xAB; 32]); // tx root
    h.extend_from_slice(&999u64.to_le_bytes()); // timestamp (unused)
    h.push(shard);
    h.extend_from_slice(&[0xAC; 32]);
    h.extend_from_slice(&[0xAD; 32]);
    h.extend_from_slice(&1u64.to_le_bytes());
    h.extend_from_slice(&[0xAE; 32]);
    h.extend_from_slice(&1u32.to_le_bytes());
    h.extend_from_slice(&[0xAF; 32]); // kyc
    h.extend_from_slice(&burn);
    for _ in 0..4 {
        h.extend_from_slice(&[0xB0; 32]);
    }
    h.extend_from_slice(&2u64.to_le_bytes());
    h.extend_from_slice(&3u32.to_le_bytes());
    h.extend_from_slice(&[0xB1; 32]);
    h.extend_from_slice(&[0xB2; 96]);
    assert_eq!(h.len(), HEADER_LEN);
    h
}

fn attested(w: &mut Vec<u8>, height: u64, shard: u8, epoch: u64, keys: &[Key], state: B32, burn: B32, signers: usize) {
    w.extend_from_slice(&header(height, shard, state, burn));
    w.extend_from_slice(&[0x77; 96]);
    let mut bf = [0u8; 33];
    for i in 0..signers {
        bf[i / 8] |= 1 << (i % 8);
    }
    w.extend_from_slice(&bf);
    w.extend_from_slice(&epoch.to_le_bytes());
    w.extend_from_slice(&[0u8; 16]);
    w.extend_from_slice(&(signers as u32).to_le_bytes());
    for k in &keys[..signers] {
        w.extend_from_slice(k);
    }
}

fn leaf_h(key: &B32, leaf: &[u8]) -> B32 {
    blake3_of(&[&[0x00], key, leaf])
}
fn node(l: &B32, r: &B32) -> B32 {
    blake3_of(&[&[0x01], l, r])
}
fn proof(w: &mut Vec<u8>, nodes: &[(B32, bool)], leaf: &[u8]) {
    w.extend_from_slice(&(nodes.len() as u32).to_le_bytes());
    for (s, l) in nodes {
        w.extend_from_slice(s);
        w.push(*l as u8);
    }
    w.extend_from_slice(&(leaf.len() as u32).to_le_bytes());
    w.extend_from_slice(leaf);
}

struct Hop {
    to_epoch: u64,
    to_keys: Vec<Key>,
    to_start_height: u64,
    to_start_time: u64,
}

/// Writes `Chain` and returns (start endpoint sans pk_root, end epoch/start height, end keys).
fn chain(w: &mut Vec<u8>, shard: u16, start_keys: &[Key], hops: &[Hop]) -> (u64, u64, Vec<Key>) {
    let (mut ep, mut sh, mut st) = (10u64, 1000u64, 1_800_000_000u64);
    let mut keys = start_keys.to_vec();
    w.extend_from_slice(&ep.to_le_bytes());
    w.extend_from_slice(&committee_root(&keys));
    w.extend_from_slice(&sh.to_le_bytes());
    w.extend_from_slice(&st.to_le_bytes());
    for k in &keys {
        w.extend_from_slice(k);
    }
    w.extend_from_slice(&(hops.len() as u32).to_le_bytes());
    for hop in hops {
        let mut leaf = vec![0x01];
        leaf.extend_from_slice(&shard.to_le_bytes());
        leaf.extend_from_slice(&ep.to_le_bytes());
        leaf.extend_from_slice(&committee_root(&keys));
        leaf.extend_from_slice(&hop.to_epoch.to_le_bytes());
        leaf.extend_from_slice(&committee_root(&hop.to_keys));
        leaf.extend_from_slice(&hop.to_start_height.to_le_bytes());
        leaf.extend_from_slice(&hop.to_start_time.to_le_bytes());
        assert_eq!(leaf.len(), 99);
        let state = leaf_h(&handoff_key(shard, hop.to_epoch), &leaf);
        attested(w, sh + 1, shard as u8, ep, &keys, state, [0x55; 32], 99);
        proof(w, &[], &leaf);
        for k in &hop.to_keys {
            w.extend_from_slice(k);
            w.extend_from_slice(&[0x33; 32]);
            w.extend_from_slice(&[0x44; 96]);
        }
        ep = hop.to_epoch;
        sh = hop.to_start_height;
        st = hop.to_start_time;
        keys = hop.to_keys.clone();
    }
    let _ = st;
    (ep, sh, keys)
}

fn status_leaf(shard: u16, height: u64, time: u64, sealed: u128, flags: u8) -> Vec<u8> {
    let mut l = vec![0x01];
    l.extend_from_slice(&shard.to_le_bytes());
    l.extend_from_slice(&height.to_le_bytes());
    l.extend_from_slice(&time.to_le_bytes());
    l.extend_from_slice(&sealed.to_le_bytes());
    l.push(flags);
    assert_eq!(l.len(), 36);
    l
}

#[derive(Clone)]
struct WLeaf {
    id: B32,
    recipient: [u8; 20],
    amount: u64,
    max_fee: u64,
    cna: u64,
    version: u8,
    sealed: u8,
}
impl WLeaf {
    fn bytes(&self) -> Vec<u8> {
        let mut l = vec![self.version];
        l.extend_from_slice(&self.id);
        l.extend_from_slice(&self.recipient);
        l.extend_from_slice(&self.amount.to_le_bytes());
        l.extend_from_slice(&self.max_fee.to_le_bytes());
        l.extend_from_slice(&self.cna.to_le_bytes());
        l.push(self.sealed);
        assert_eq!(l.len(), 78);
        l
    }
}

const T: u64 = 1_800_000_000 + 10 * SECS_PER_DAY;

fn good_leaves(n: usize) -> Vec<WLeaf> {
    (0..n)
        .map(|i| {
            let mut id = [0u8; 32];
            id[31] = (i + 1) as u8;
            WLeaf {
                id,
                recipient: [0x99; 20],
                amount: 50_000_000 + i as u64,
                max_fee: 1_000_000,
                cna: T + 30 * SECS_PER_DAY,
                version: 0x02,
                sealed: 1,
            }
        })
        .collect()
}

/// Status + leaves in a linear blake3 chain: root = H(…H(H(h_s, h_0), h_1)…, h_{n−1}).
fn burn_tree(shard: u16, status: &[u8], leaves: &[WLeaf]) -> (B32, Vec<(B32, bool)>, Vec<Vec<(B32, bool)>>) {
    let hs = leaf_h(&status_key(shard), status);
    let hl: Vec<B32> = leaves.iter().map(|l| leaf_h(&egress_key(&l.id), &l.bytes())).collect();
    let mut accs = vec![hs];
    for h in &hl {
        let a = node(accs.last().unwrap(), h);
        accs.push(a);
    }
    let sp: Vec<(B32, bool)> = hl.iter().map(|h| (*h, true)).collect();
    let lps = (0..leaves.len())
        .map(|j| {
            let mut v = vec![(accs[j], false)];
            v.extend(hl[j + 1..].iter().map(|h| (*h, true)));
            v
        })
        .collect();
    (*accs.last().unwrap(), sp, lps)
}

struct BatchCfg {
    shard: u16,
    hops: Vec<Hop>,
    leaves: Vec<WLeaf>,
    status_flags: u8,
    signers: usize,
    trailing: bool,
}

fn default_hops() -> Vec<Hop> {
    vec![
        Hop { to_epoch: 11, to_keys: committee(2), to_start_height: 2000, to_start_time: 1_800_000_100 },
        // G-5 same-root hop
        Hop { to_epoch: 12, to_keys: committee(2), to_start_height: 3000, to_start_time: 1_800_000_100 },
    ]
}

fn batch_wit(c: &BatchCfg) -> Vec<u8> {
    let mut w = vec![0xE1, 0x02];
    w.extend_from_slice(&[0x42; 32]);
    w.extend_from_slice(&c.shard.to_le_bytes());
    let p = c8(1_800_000_000);
    for v in [p.deployed_at, p.min_withdrawal, p.cap_initial, p.cap_step, p.cap_final, p.claim_window] {
        w.extend_from_slice(&v.to_le_bytes());
    }
    let (ep, sh, keys) = chain(&mut w, c.shard, &committee(1), &c.hops);
    let st = status_leaf(c.shard, sh + 4, T, 777_000_000, c.status_flags);
    let (root, sp, lps) = burn_tree(c.shard, &st, &c.leaves);
    attested(&mut w, sh + 5, c.shard as u8, ep, &keys, [0x66; 32], root, c.signers);
    proof(&mut w, &sp, &st);
    w.extend_from_slice(&42u64.to_le_bytes());
    w.extend_from_slice(&[0xA7; 20]);
    w.extend_from_slice(&[0xFE; 20]);
    w.extend_from_slice(&(c.leaves.len() as u32).to_le_bytes());
    for (l, p) in c.leaves.iter().zip(lps.iter()) {
        proof(&mut w, p, &l.bytes());
    }
    if c.trailing {
        w.push(0);
    }
    w
}

fn cfg() -> BatchCfg {
    BatchCfg { shard: 3, hops: default_hops(), leaves: good_leaves(3), status_flags: 0, signers: 99, trailing: false }
}

#[test]
fn batch_pv_layout() {
    let c = cfg();
    let pv = run_batch::<MockBls>(&batch_wit(&c)).unwrap();
    assert_eq!(pv.len(), 736);
    let net = network_id(&[0x42; 32]);
    assert_eq!(word(&pv, 0), tag_batch());
    assert_eq!(word(&pv, 1), w_u64(0x0301));
    assert_eq!(word(&pv, 2), w_u64(1));
    assert_eq!(word(&pv, 3), net);
    assert_eq!(word(&pv, 4), w_addr(&[0xA7; 20]));
    assert_eq!(word(&pv, 5), w_u64(3));
    assert_eq!(word(&pv, 6), w_u64(42));
    let k1 = committee(1);
    let start = Endpoint {
        epoch: 10,
        committee_root: committee_root(&k1),
        pk_root: pk_root::<MockBls>(&k1).unwrap(),
        start_height: 1000,
        start_time: 1_800_000_000,
    };
    assert_eq!(word(&pv, 7), anchor_commit(&net, 3, &start));
    assert_eq!(word(&pv, 8), w_u64(1000));
    assert_eq!(word(&pv, 9), w_u64(12));
    let k2 = committee(2);
    assert_eq!(word(&pv, 10), committee_root(&k2));
    assert_eq!(word(&pv, 11), pk_root::<MockBls>(&k2).unwrap());
    assert_eq!(word(&pv, 12), w_u64(3000));
    assert_eq!(word(&pv, 13), w_u64(1_800_000_100));
    let hs: Vec<B32> = c
        .leaves
        .iter()
        .enumerate()
        .map(|(i, l)| leaf_hash(3, 42, i as u32, &l.id, &l.recipient, l.amount, l.max_fee, l.cna))
        .collect();
    assert_eq!(word(&pv, 14), leaf_root(&hs));
    assert_eq!(word(&pv, 15), w_u64(3));
    assert_eq!(word(&pv, 16), w_u64(150_000_003));
    assert_eq!(word(&pv, 17), w_addr(&[0xFE; 20]));
    assert_eq!(word(&pv, 18), w_u128(777_000_000));
    assert_eq!(word(&pv, 19), w_u64(0));
    assert_eq!(word(&pv, 20), w_u64(3004));
    assert_eq!(word(&pv, 21), w_u64(T));
    assert_eq!(word(&pv, 22), c8(1_800_000_000).digest());

    // halt bit passes through; zero hops accepted (end == start)
    let mut c2 = cfg();
    c2.status_flags = 1;
    c2.hops.clear();
    let pv2 = run_batch::<MockBls>(&batch_wit(&c2)).unwrap();
    assert_eq!(word(&pv2, 19), w_u64(1));
    assert_eq!(word(&pv2, 11), pk_root::<MockBls>(&k1).unwrap());
    assert_eq!(word(&pv2, 9), w_u64(10));
}

#[test]
fn batch_rejections() {
    let rej = |c: &BatchCfg| run_batch::<MockBls>(&batch_wit(c)).unwrap_err();
    let mut c = cfg();
    c.trailing = true;
    assert_eq!(rej(&c), "read: trailing bytes");
    let mut c = cfg();
    c.signers = 98;
    assert!(rej(&c).starts_with("attested: popcount"));
    let mut c = cfg();
    c.status_flags = 2;
    assert_eq!(rej(&c), "status: reserved flag bits set");
    let mut c = cfg();
    c.shard = 40;
    assert_eq!(rej(&c), "shard > 39");
    let mut c = cfg();
    c.leaves.swap(0, 1);
    assert_eq!(rej(&c), "leaf: ids not strictly ascending");
    let mut c = cfg();
    c.leaves[1].id = c.leaves[0].id;
    assert_eq!(rej(&c), "leaf: ids not strictly ascending");
    let mut c = cfg();
    c.leaves[0].max_fee = c.leaves[0].amount;
    assert_eq!(rej(&c), "leaf: max_fee >= amount");
    let mut c = cfg();
    c.leaves[0].cna = T;
    assert!(rej(&c).starts_with("leaf: claim_not_after"));
    let mut c = cfg();
    c.leaves[0].cna = T + 2_592_001;
    assert!(rej(&c).starts_with("leaf: claim_not_after"));
    let mut c = cfg();
    c.leaves[0].cna = T + 2_592_000; // inclusive upper bound
    run_batch::<MockBls>(&batch_wit(&c)).unwrap();
    let mut c = cfg();
    c.leaves[0].amount = 9_999_999;
    c.leaves[0].max_fee = 0;
    assert!(rej(&c).starts_with("leaf: amount"));
    let mut c = cfg();
    // day 10 ⇒ cap = 20 000 + 9 × 1 000 USDC
    c.leaves[0].amount = 29_000_000_001;
    assert!(rej(&c).starts_with("leaf: amount"));
    let mut c = cfg();
    c.leaves[0].amount = 29_000_000_000;
    run_batch::<MockBls>(&batch_wit(&c)).unwrap();
    let mut c = cfg();
    c.leaves[0].sealed = 2;
    assert_eq!(rej(&c), "leaf: sealed != 1");
    let mut c = cfg();
    c.leaves[0].version = 0x01;
    assert_eq!(rej(&c), "leaf: version");
    let mut c = cfg();
    c.leaves[0].recipient = [0; 20];
    assert_eq!(rej(&c), "leaf: recipient zero");
    let mut c = cfg();
    c.hops[1].to_start_height = 1000 + MAX_SPAN + 1;
    assert_eq!(rej(&c), "chain: span > 201600");
    let mut c = cfg();
    c.hops[1].to_start_height = 1000 + MAX_SPAN;
    run_batch::<MockBls>(&batch_wit(&c)).unwrap();
    let mut c = cfg();
    c.hops[1].to_epoch = 11;
    assert_eq!(rej(&c), "hop: to_epoch not increasing");
    let mut c = cfg();
    c.hops[1].to_start_time = 1_800_000_099;
    assert_eq!(rej(&c), "hop: to_start_time zero or regressing");
    let mut c = cfg();
    let mut ks = committee(2);
    ks.swap(0, 1);
    c.hops[0].to_keys = ks;
    assert_eq!(rej(&c), "committee: keys not strictly ascending");
    let c = cfg();
    let mut w = batch_wit(&c);
    w.pop();
    assert_eq!(run_batch::<MockBls>(&w).unwrap_err(), "read: out of bounds");
}

fn keepalive_wit(shards: &[u16]) -> Vec<u8> {
    let mut w = vec![0xE2, 0x02];
    w.extend_from_slice(&[0x42; 32]);
    w.push(0x02);
    w.extend_from_slice(&[0xA7; 20]);
    w.extend_from_slice(&(shards.len() as u32).to_le_bytes());
    for (n, &s) in shards.iter().enumerate() {
        w.extend_from_slice(&s.to_le_bytes());
        let hops = if n == 0 { vec![] } else { default_hops() };
        let (ep, sh, keys) = chain(&mut w, s, &committee(1), &hops);
        let st = status_leaf(s, sh + 1, T, 5 + n as u128, (n % 2) as u8);
        let (root, sp, _) = burn_tree(s, &st, &[]);
        attested(&mut w, sh + 2, s as u8, ep, &keys, [0x66; 32], root, 129);
        proof(&mut w, &sp, &st);
    }
    w
}

#[test]
fn keepalive_pv_layout() {
    let pv = run_keepalive::<MockBls>(&keepalive_wit(&[0, 7])).unwrap();
    assert_eq!(pv.len(), 6 * 32 + 12 * 32 * 2);
    let net = network_id(&[0x42; 32]);
    assert_eq!(word(&pv, 0), tag_keepalive());
    assert_eq!(word(&pv, 1), w_u64(0x0302));
    assert_eq!(word(&pv, 2), w_u64(1));
    assert_eq!(word(&pv, 3), net);
    assert_eq!(word(&pv, 4), w_addr(&[0xA7; 20]));
    assert_eq!(word(&pv, 5), w_u64(2));
    let k1 = committee(1);
    let k2 = committee(2);
    let start = Endpoint {
        epoch: 10,
        committee_root: committee_root(&k1),
        pk_root: pk_root::<MockBls>(&k1).unwrap(),
        start_height: 1000,
        start_time: 1_800_000_000,
    };
    // item 0: shard 0, zero hops
    assert_eq!(word(&pv, 6), w_u64(0));
    assert_eq!(word(&pv, 7), anchor_commit(&net, 0, &start));
    assert_eq!(word(&pv, 8), w_u64(1000));
    assert_eq!(word(&pv, 9), w_u64(10));
    assert_eq!(word(&pv, 10), committee_root(&k1));
    assert_eq!(word(&pv, 11), start.pk_root);
    assert_eq!(word(&pv, 12), w_u64(1000));
    assert_eq!(word(&pv, 13), w_u64(1_800_000_000));
    assert_eq!(word(&pv, 14), w_u128(5));
    assert_eq!(word(&pv, 15), w_u64(0));
    assert_eq!(word(&pv, 16), w_u64(T));
    assert_eq!(word(&pv, 17), w_u64(1)); // 0 hops ⇒ committee_unchanged
    // item 1: shard 7, two hops (root change then same-root)
    assert_eq!(word(&pv, 18), w_u64(7));
    assert_eq!(word(&pv, 19), anchor_commit(&net, 7, &start));
    assert_eq!(word(&pv, 21), w_u64(12));
    assert_eq!(word(&pv, 22), committee_root(&k2));
    assert_eq!(word(&pv, 23), pk_root::<MockBls>(&k2).unwrap());
    assert_eq!(word(&pv, 24), w_u64(3000));
    assert_eq!(word(&pv, 26), w_u128(6));
    assert_eq!(word(&pv, 27), w_u64(1));
    assert_eq!(word(&pv, 28), w_u64(T));
    assert_eq!(word(&pv, 29), w_u64(0)); // one hop changed the root

    assert_eq!(run_keepalive::<MockBls>(&keepalive_wit(&[7, 7])).unwrap_err(), "keepalive: shards not strictly ascending");
    assert_eq!(run_keepalive::<MockBls>(&keepalive_wit(&[])).unwrap_err(), "keepalive: count out of range");
}

fn activate_wit(new_shard: u16, sponsor_in_leaf: u16) -> Vec<u8> {
    let sponsor = 2u16;
    let mut w = vec![0xE2, 0x02];
    w.extend_from_slice(&[0x42; 32]);
    w.push(0x03);
    w.extend_from_slice(&[0xA7; 20]);
    w.extend_from_slice(&sponsor.to_le_bytes());
    let (ep, sh, keys) = chain(&mut w, sponsor, &committee(1), &default_hops()[..1]);
    let nk = committee(5);
    let mut leaf = vec![0x01];
    leaf.extend_from_slice(&new_shard.to_le_bytes());
    leaf.extend_from_slice(&sponsor_in_leaf.to_le_bytes());
    leaf.extend_from_slice(&77u64.to_le_bytes());
    leaf.extend_from_slice(&committee_root(&nk));
    leaf.extend_from_slice(&5000u64.to_le_bytes());
    leaf.extend_from_slice(&1_900_000_000u64.to_le_bytes());
    assert_eq!(leaf.len(), 61);
    let state = leaf_h(&activate_key(new_shard), &leaf);
    attested(&mut w, sh, sponsor as u8, ep, &keys, state, [0x12; 32], 100);
    proof(&mut w, &[], &leaf);
    for k in &nk {
        w.extend_from_slice(k);
        w.extend_from_slice(&[0x33; 32]);
        w.extend_from_slice(&[0x44; 96]);
    }
    w
}

#[test]
fn activate_pv_layout() {
    let pv = run_keepalive::<MockBls>(&activate_wit(9, 2)).unwrap();
    assert_eq!(pv.len(), 448);
    let net = network_id(&[0x42; 32]);
    let k1 = committee(1);
    let nk = committee(5);
    let start = Endpoint {
        epoch: 10,
        committee_root: committee_root(&k1),
        pk_root: pk_root::<MockBls>(&k1).unwrap(),
        start_height: 1000,
        start_time: 1_800_000_000,
    };
    assert_eq!(word(&pv, 0), tag_activate());
    assert_eq!(word(&pv, 1), w_u64(0x0303));
    assert_eq!(word(&pv, 5), w_u64(2));
    assert_eq!(word(&pv, 6), anchor_commit(&net, 2, &start));
    assert_eq!(word(&pv, 7), w_u64(1000));
    assert_eq!(word(&pv, 8), w_u64(9));
    assert_eq!(word(&pv, 9), w_u64(77));
    assert_eq!(word(&pv, 10), committee_root(&nk));
    assert_eq!(word(&pv, 11), pk_root::<MockBls>(&nk).unwrap());
    assert_eq!(word(&pv, 12), w_u64(5000));
    assert_eq!(word(&pv, 13), w_u64(1_900_000_000));
    assert_eq!(run_keepalive::<MockBls>(&activate_wit(2, 2)).unwrap_err(), "activate: new_shard == sponsor_shard");
    assert_eq!(run_keepalive::<MockBls>(&activate_wit(9, 3)).unwrap_err(), "activate: sponsor_shard != chain shard");
    assert_eq!(run_keepalive::<MockBls>(&activate_wit(40, 2)).unwrap_err(), "activate: new_shard > 39");
}

#[test]
fn keepalive_committee_unchanged_same_root_hops() {
    let s = 4u16;
    let mut w = vec![0xE2, 0x02];
    w.extend_from_slice(&[0x42; 32]);
    w.push(0x02);
    w.extend_from_slice(&[0xA7; 20]);
    w.extend_from_slice(&1u32.to_le_bytes());
    w.extend_from_slice(&s.to_le_bytes());
    let hops = vec![
        Hop { to_epoch: 11, to_keys: committee(1), to_start_height: 2000, to_start_time: 1_800_000_000 },
        Hop { to_epoch: 13, to_keys: committee(1), to_start_height: 2500, to_start_time: 1_800_000_050 },
    ];
    let (ep, sh, keys) = chain(&mut w, s, &committee(1), &hops);
    let st = status_leaf(s, sh, T, 9, 0);
    let (root, sp, _) = burn_tree(s, &st, &[]);
    attested(&mut w, sh, s as u8, ep, &keys, [0x66; 32], root, 99);
    proof(&mut w, &sp, &st);
    let pv = run_keepalive::<MockBls>(&w).unwrap();
    assert_eq!(pv.len(), 6 * 32 + 12 * 32);
    assert_eq!(word(&pv, 9), w_u64(13));
    assert_eq!(word(&pv, 10), committee_root(&committee(1)));
    assert_eq!(word(&pv, 16), w_u64(T));
    assert_eq!(word(&pv, 17), w_u64(1));
}
