//! Native unit tests of the rule primitives (P3-B §4.3 item 1 subset; mutation tests on real data live in the host).

extern crate std;

use crate::bls::*;
use crate::link::{churn_e, threshold_holds, GWEI_PER_ETH};
use crate::sha::h64;
use crate::ssz::*;
use crate::Reject;
use alloc::vec::Vec;
use crate::blsffi::*;
use blst::min_pk::{PublicKey, SecretKey, Signature};

fn sk(i: u64) -> SecretKey {
    let mut ikm = [7u8; 32];
    ikm[..8].copy_from_slice(&i.to_le_bytes());
    SecretKey::key_gen(&ikm, &[]).unwrap()
}
fn pk_xy(i: u64) -> [u8; 96] {
    sk(i).sk_to_pk().serialize()
}
fn pk_c(i: u64) -> [u8; 48] {
    sk(i).sk_to_pk().compress()
}

#[test]
fn merk_matches_naive_padding() {
    let zh = Zh::new();
    for n in [0usize, 1, 2, 3, 5, 8, 13, 31, 32] {
        let leaves: Vec<[u8; 32]> = (0..n).map(|i| [i as u8 + 1; 32]).collect();
        // naive: pad to 2^5 with zero chunks
        let mut layer = leaves.clone();
        layer.resize(32, [0u8; 32]);
        while layer.len() > 1 {
            layer = layer.chunks(2).map(|c| h64(&c[0], &c[1])).collect();
        }
        assert_eq!(merkle_small(&leaves, 5, &zh), layer[0], "n={n}");
    }
}

#[test]
fn multiproof_roundtrip_and_negatives() {
    // depth-4 tree of 16 distinct leaves
    let leaves: Vec<[u8; 32]> = (0..16u8).map(|i| [i + 1; 32]).collect();
    let mut layers = alloc::vec![leaves.clone()];
    while layers.last().unwrap().len() > 1 {
        let l = layers.last().unwrap();
        layers.push(l.chunks(2).map(|c| h64(&c[0], &c[1])).collect());
    }
    let root = layers[4][0];
    let node = |g: u64| -> [u8; 32] {
        let d = depth_of(g);
        layers[(4 - d) as usize][(g - (1 << d)) as usize]
    };
    // leaves at positions 2, 3, 9 → gindices 18, 19, 25; helpers per get_helper_indices: 24, 13, 8, 2? computed:
    let idx = [25u64, 19, 18];
    let mut helpers_g: Vec<u64> = Vec::new();
    {
        let mut path = std::collections::BTreeSet::new();
        let mut hs = std::collections::BTreeSet::new();
        for &i in &idx {
            let mut g = i;
            while g > 1 {
                path.insert(g);
                hs.insert(g ^ 1);
                g >>= 1;
            }
        }
        helpers_g.extend(hs.difference(&path));
        helpers_g.sort_unstable_by(|a, b| b.cmp(a));
    }
    let helpers: Vec<[u8; 32]> = helpers_g.iter().map(|&g| node(g)).collect();
    let ls: Vec<(u64, [u8; 32])> = idx.iter().map(|&g| (g, node(g))).collect();
    assert_eq!(multiproof_root(&ls, &helpers).unwrap(), root);
    // wrong leaf
    let mut bad = ls.clone();
    bad[1].1[0] ^= 1;
    assert_ne!(multiproof_root(&bad, &helpers).unwrap(), root);
    // extra / missing helper
    let mut more = helpers.clone();
    more.push([0u8; 32]);
    assert_eq!(multiproof_root(&ls, &more), Err(Reject::Proof));
    assert_eq!(multiproof_root(&ls, &helpers[..helpers.len() - 1]), Err(Reject::Proof));
    // ascending order rejected
    let mut asc = ls.clone();
    asc.reverse();
    assert_eq!(multiproof_root(&asc, &helpers), Err(Reject::Proof));
    // leaf + its ancestor rejected (collision)
    let anc = [(25u64, node(25)), (12, node(12))];
    let h2: Vec<[u8; 32]> = [24u64, 13, 7, 2].iter().map(|&g| node(g)).collect();
    assert!(multiproof_root(&anc, &h2).is_err());
}

#[test]
fn pubkey_validation() {
    let c = pk_c(5);
    let u = pk_xy(5);
    let y: [u8; 48] = u[48..].try_into().unwrap();
    assert_eq!(validate_pubkey_with_y(&c, &y).unwrap(), u);
    // the other root (−y): take the y of the encoding with the sign bit flipped
    let mut cc = c;
    cc[0] ^= 0x20;
    let yn: [u8; 48] = PublicKey::from_bytes(&cc).unwrap().serialize()[48..].try_into().unwrap();
    assert_ne!(yn, y);
    assert_eq!(validate_pubkey_with_y(&c, &yn), Err(Reject::Pubkey));
    // y off curve
    let mut yb = y;
    yb[47] ^= 1;
    assert_eq!(validate_pubkey_with_y(&c, &yb), Err(Reject::Pubkey));
    // infinity encoding
    let mut inf = [0u8; 48];
    inf[0] = 0xc0;
    assert_eq!(validate_pubkey_with_y(&inf, &[0u8; 48]), Err(Reject::Pubkey));
    // y ≥ p (non-canonical)
    assert_eq!(validate_pubkey_with_y(&c, &[0xff; 48]), Err(Reject::Pubkey));
    // on-curve point outside G1
    let mut found = false;
    for x0 in 1u8..=255 {
        let mut b = [0u8; 48];
        b[0] = 0x80;
        b[47] = x0;
        if let Ok(q) = PublicKey::from_bytes(&b) {
            if PublicKey::key_validate(&b).is_err() {
                let qy: [u8; 48] = q.serialize()[48..].try_into().unwrap();
                assert_eq!(validate_pubkey_with_y(&b, &qy), Err(Reject::Pubkey));
                found = true;
                break;
            }
        }
    }
    assert!(found);
    assert!(p1_in_g1(&p1_deserialize(&u).unwrap()));
}

#[test]
fn batch_fast_aggregate_verify() {
    let msgs = [[1u8; 32], [2u8; 32], [1u8; 32]];
    let groups: [&[u64]; 3] = [&[1, 2, 3], &[4, 5], &[6]];
    let mut items = Vec::new();
    for (m, g) in msgs.iter().zip(groups.iter()) {
        let mut agg = blst::blst_p1::default();
        let mut sigs: Vec<Signature> = Vec::new();
        for &i in g.iter() {
            agg = p1_add_affine(&agg, &p1_deserialize(&pk_xy(i)).unwrap());
            sigs.push(sk(i).sign(m, DST, &[]));
        }
        let refs: Vec<&Signature> = sigs.iter().collect();
        let s = blst::min_pk::AggregateSignature::aggregate(&refs, true).unwrap().to_signature();
        let dec = decode_signature(&s.compress()).unwrap();
        let y: [u8; 96] = s.serialize()[96..].try_into().unwrap();
        assert_eq!(p2_compress(&decode_signature_with_y(&s.compress(), &y).unwrap()), s.compress());
        let mut cc = s.compress();
        cc[0] ^= 0x20;
        let yn: [u8; 96] = Signature::from_bytes(&cc).unwrap().serialize()[96..].try_into().unwrap();
        assert_eq!(decode_signature_with_y(&s.compress(), &yn), Err(Reject::Signature));
        items.push(BatchItem { agg_pk: agg, msg: *m, sig: dec });
    }
    let seed = fs_seed(&[[9u8; 32]]);
    assert!(batch_verify(&items, &seed).is_ok());
    // swap two signatures → reject
    let s0 = items[0].sig;
    items[0].sig = items[1].sig;
    items[1].sig = s0;
    assert_eq!(batch_verify(&items, &seed), Err(Reject::Signature));
    items[1].sig = items[0].sig;
    items[0].sig = s0;
    assert!(batch_verify(&items, &seed).is_ok());
    // drop keys from an aggregate → reject
    let saved = items[0].agg_pk;
    items[0].agg_pk = p1_add_affine(&blst::blst_p1::default(), &p1_deserialize(&pk_xy(2)).unwrap());
    assert_eq!(batch_verify(&items, &seed), Err(Reject::Signature));
    // identity aggregate → reject
    items[0].agg_pk = blst::blst_p1::default();
    assert_eq!(batch_verify(&items, &seed), Err(Reject::Signature));
    items[0].agg_pk = saved;
    assert!(batch_verify(&items, &seed).is_ok());
    // identity signature undecodable
    let mut inf = [0u8; 96];
    inf[0] = 0xc0;
    assert_eq!(decode_signature(&inf), Err(Reject::Signature));
}

#[test]
fn churn_and_threshold_boundaries() {
    // W small → floor 128 ETH; W large → W/65536 rounded down; ae capped at 256 ETH
    assert_eq!(churn_e(0), (128 * GWEI_PER_ETH, 128 * GWEI_PER_ETH));
    let w = 36_000_000 * GWEI_PER_ETH;
    let (ae, bc) = churn_e(w);
    assert_eq!(bc, (w / 65536) - (w / 65536) % GWEI_PER_ETH);
    assert_eq!(ae, 256 * GWEI_PER_ETH);
    // exact equality passes, 1 gwei less fails
    let (wq, inf, out, t) = (1_000_000u128, 1_000u128, 500u128, 8500u16);
    let need = (t as u128 * (wq + inf) + 10_000 * out).div_ceil(10_000);
    assert!(threshold_holds(need, wq, inf, out, t).unwrap());
    assert!(!threshold_holds(need - 1, wq, inf, out, t).unwrap());
    // overflow → reject
    assert_eq!(threshold_holds(u128::MAX, 1, 0, 0, t), Err(Reject::Threshold));
}

#[test]
fn header_and_domain_known_answer() {
    // mainnet C0 used in the host replay (slot 15616480): header root must equal the finalized checkpoint root
    let zh = Zh::new();
    let h = Header {
        slot: 15616480,
        proposer_index: 2333527,
        parent_root: hex32("9b8bc404c666ea226c8dfa205b194f957904d937fdd66df011b3fbf1134088a5"),
        state_root: hex32("475d4038b4c55c5873f92dcdffaf0392f5b44550de881a18851154344920a2da"),
        body_root: hex32("f4de9a52024d11b443b0d964424e408d41fb3eb1c328200e44b5c4a76cdf0950"),
    };
    assert_eq!(h.root(&zh), hex32("ddbce39d55c5fb118575b87b953ab4310a11508d7870ed762aa0861a605ce716"));
}

fn hex32(s: &str) -> [u8; 32] {
    let mut o = [0u8; 32];
    for i in 0..32 {
        o[i] = u8::from_str_radix(&s[2 * i..2 * i + 2], 16).unwrap();
    }
    o
}

// ---------- synthetic diff step (M0e §1.3; root-consistent forgeries for P-14 / P-15) ----------

use crate::input::{Reader, SliceSource};
use crate::table::{diff, read_table, rebind, view_acc, RegistryFacts, View};

const NV: u64 = 40;

fn val(i: u64, exit: u64) -> Validator {
    let pk = pk_c(i + 1);
    Validator {
        pubkey: pk,
        withdrawal_credentials: [i as u8; 32],
        effective_balance: 32_000_000_000,
        slashed: false,
        activation_eligibility_epoch: 0,
        activation_epoch: 0,
        exit_epoch: exit,
        withdrawable_epoch: FAR_FUTURE_EPOCH,
    }
}

fn enc(v: &Validator) -> [u8; VALIDATOR_SSZ_LEN] {
    let mut b = [0u8; VALIDATOR_SSZ_LEN];
    b[0..48].copy_from_slice(&v.pubkey);
    b[48..80].copy_from_slice(&v.withdrawal_credentials);
    b[80..88].copy_from_slice(&v.effective_balance.to_le_bytes());
    b[88] = v.slashed as u8;
    b[89..97].copy_from_slice(&v.activation_eligibility_epoch.to_le_bytes());
    b[97..105].copy_from_slice(&v.activation_epoch.to_le_bytes());
    b[105..113].copy_from_slice(&v.exit_epoch.to_le_bytes());
    b[113..121].copy_from_slice(&v.withdrawable_epoch.to_le_bytes());
    b
}

fn y_of(v: &Validator) -> [u8; 48] {
    match PublicKey::key_validate(&v.pubkey) {
        Ok(p) => p.serialize()[48..].try_into().unwrap(),
        Err(_) => [0u8; 48], // invalid key: any hint (the guest must reject a member with it)
    }
}

/// sparse depth-40 tree node oracle over `leaves`
fn node(leaves: &[[u8; 32]], g: u64, zh: &Zh) -> [u8; 32] {
    let d = depth_of(g);
    let span = 40 - d;
    let start = (g - (1u64 << d)) << span;
    if start >= leaves.len() as u64 {
        return zh.0[span as usize];
    }
    if span == 0 {
        return leaves[start as usize];
    }
    h64(&node(leaves, 2 * g, zh), &node(leaves, 2 * g + 1, zh))
}

fn helper_gs(idx: &[u64]) -> Vec<u64> {
    let mut path = std::collections::BTreeSet::new();
    let mut hs = std::collections::BTreeSet::new();
    for &i in idx {
        let mut g = i;
        while g > 1 {
            path.insert(g);
            hs.insert(g ^ 1);
            g >>= 1;
        }
    }
    let mut v: Vec<u64> = hs.difference(&path).copied().collect();
    v.sort_unstable_by(|a, b| b.cmp(a));
    v
}

fn facts(vals: &[Validator], epoch: u64, zh: &Zh) -> RegistryFacts {
    let leaves: Vec<[u8; 32]> = vals.iter().map(|v| v.root(zh)).collect();
    RegistryFacts {
        epoch,
        root: [epoch as u8; 32],
        n: vals.len() as u64,
        data_root: node(&leaves, 1, zh),
        dep_btc: 0,
        exit_btc: 0,
        cons_btc: 0,
        state_epoch: epoch,
    }
}

fn rebind_view(vals: &[Validator], epoch: u64, zh: &Zh) -> View {
    let mut w = Vec::new();
    for v in vals {
        w.extend_from_slice(&enc(v));
        if v.exit_epoch > epoch {
            w.extend_from_slice(&y_of(v));
        }
    }
    let mut r = Reader::new(SliceSource::new(&w));
    rebind(&mut r, facts(vals, epoch, zh), 8, zh).unwrap()
}

/// diff witness: opened = indices where a/b differ (+ new), or `force` (list) instead; `new_override` replaces b leaves
/// only inside the witness (helpers still from `b_tree` values), modelling root-consistent or inconsistent forgeries.
fn diff_wit(a: &[Validator], b: &[Validator], eb: u64, opened: &[u64], zh: &Zh) -> Vec<u8> {
    let bl: Vec<[u8; 32]> = b.iter().map(|v| v.root(zh)).collect();
    let mut w = Vec::new();
    w.extend_from_slice(&(opened.len() as u32).to_le_bytes());
    for &i in opened {
        w.extend_from_slice(&i.to_le_bytes());
        if i < a.len() as u64 {
            w.extend_from_slice(&enc(&a[i as usize]));
        }
        w.extend_from_slice(&enc(&b[i as usize]));
        if i >= a.len() as u64 && b[i as usize].exit_epoch > eb {
            w.extend_from_slice(&y_of(&b[i as usize]));
        }
    }
    let gs: Vec<u64> = opened.iter().map(|i| (1u64 << 40) + i).collect();
    let hs = helper_gs(&gs);
    w.extend_from_slice(&(hs.len() as u32).to_le_bytes());
    for g in hs {
        w.extend_from_slice(&node(&bl, g, zh));
    }
    w
}

fn changed(a: &[Validator], b: &[Validator]) -> Vec<u64> {
    let mut o: Vec<u64> = (0..a.len()).filter(|&i| a[i] != b[i]).map(|i| i as u64).collect();
    o.extend(a.len() as u64..b.len() as u64);
    o
}

fn base() -> (Vec<Validator>, Vec<Validator>) {
    let (ea, eb) = (100u64, 103u64);
    let mut a: Vec<Validator> = (0..NV).map(|i| val(i, FAR_FUTURE_EPOCH)).collect();
    a[3].exit_epoch = 50; // long exited (non-member at a)
    a[4].exit_epoch = 102; // member at a, evicted by the guest at b (unopened)
    a[5].activation_epoch = FAR_FUTURE_EPOCH; // pending
    let mut b = a.clone();
    b[7].effective_balance = 31_000_000_000;
    b[8].exit_epoch = 101; // exit initiated, ≤ E_b ⇒ evicted
    b[9].exit_epoch = 200; // exit initiated, > E_b ⇒ stays
    b[10].slashed = true;
    b[10].exit_epoch = 300;
    b[5].activation_epoch = 102;
    b[11].withdrawal_credentials = [0xee; 32];
    b.push(val(NV, FAR_FUTURE_EPOCH));
    b.push(val(NV + 1, FAR_FUTURE_EPOCH));
    let _ = (ea, eb);
    (a, b)
}

#[test]
fn diff_equals_rebind_and_rejects_forgeries() {
    let zh = Zh::new();
    let (ea, eb) = (100u64, 103u64);
    let (a, b) = base();
    let va = rebind_view(&a, ea, &zh);
    let fb = facts(&b, eb, &zh);
    // honest
    let w = diff_wit(&a, &b, eb, &changed(&a, &b), &zh);
    let vb = diff(&mut Reader::new(SliceSource::new(&w)), &va, fb, 8, &zh).unwrap();
    let rb = rebind_view(&b, eb, &zh);
    assert_eq!(view_acc(&vb, &zh).unwrap(), view_acc(&rb, &zh).unwrap(), "diff A == rebind A");
    assert_eq!(vb.idx, rb.idx);
    assert!(vb.get(4).is_none() && vb.get(8).is_none() && vb.get(9).is_some() && vb.get(3).is_none());
    assert_eq!(vb.w, rb.w);
    // table-mode read of the serialized view reproduces A
    let mut tw = Vec::new();
    tw.extend_from_slice(&(vb.recs.len() as u64).to_le_bytes());
    let mut buf = [0u8; crate::table::REC_LEN];
    for (i, r) in vb.idx.iter().zip(vb.recs.iter()) {
        crate::table::serialize_rec(*i, r, &mut buf);
        tw.extend_from_slice(&buf);
    }
    let (_, at) = read_table(&mut Reader::new(SliceSource::new(&tw)), fb, 8, &zh).unwrap();
    assert_eq!(at, view_acc(&vb, &zh).unwrap());

    // omit a changed index → SSZ root mismatch
    let mut o = changed(&a, &b);
    o.retain(|&i| i != 8);
    let w = diff_wit(&a, &b, eb, &o, &zh);
    assert_eq!(diff(&mut Reader::new(SliceSource::new(&w)), &va, fb, 8, &zh).err(), Some(Reject::Proof));
    // omit a fresh index → coverage
    let mut o = changed(&a, &b);
    o.pop();
    let w = diff_wit(&a, &b, eb, &o, &zh);
    assert!(diff(&mut Reader::new(SliceSource::new(&w)), &va, fb, 8, &zh).is_err());

    // root-consistent revive (P-15): b' has a[3] (exited) back to FAR — roots of b' are self-consistent
    let mut b2 = b.clone();
    b2[3].exit_epoch = FAR_FUTURE_EPOCH;
    let w = diff_wit(&a, &b2, eb, &changed(&a, &b2), &zh);
    assert_eq!(diff(&mut Reader::new(SliceSource::new(&w)), &va, facts(&b2, eb, &zh), 8, &zh).err(), Some(Reject::Monotonic));
    // root-consistent pubkey change (P-15)
    let mut b3 = b.clone();
    b3[12].pubkey = val(999, 0).pubkey;
    let w = diff_wit(&a, &b3, eb, &changed(&a, &b3), &zh);
    assert_eq!(diff(&mut Reader::new(SliceSource::new(&w)), &va, facts(&b3, eb, &zh), 8, &zh).err(), Some(Reject::Monotonic));
    // forged exit (≤ E_b) to evict an active member without a real change: roots inconsistent → Proof
    let mut b4 = b.clone();
    b4[20].exit_epoch = 101;
    let w = diff_wit(&a, &b4, eb, &changed(&a, &b4), &zh);
    assert_eq!(diff(&mut Reader::new(SliceSource::new(&w)), &va, fb, 8, &zh).err(), Some(Reject::Proof));

    // P-14: a view with a hidden member (index 6 removed from T_a) and 6 opened → cross-check
    let mut va_h = rebind_view(&a, ea, &zh);
    let pos = va_h.map[6] as usize - 1;
    va_h.map[6] = 0;
    let _ = pos;
    let mut b5 = b.clone();
    b5[6].effective_balance = 30_000_000_000;
    let w = diff_wit(&a, &b5, eb, &changed(&a, &b5), &zh);
    assert_eq!(diff(&mut Reader::new(SliceSource::new(&w)), &va_h, facts(&b5, eb, &zh), 8, &zh).err(), Some(Reject::CrossCheck));
}

#[test]
fn table_structure_rejections() {
    let zh = Zh::new();
    let (a, _) = base();
    let va = rebind_view(&a, 100, &zh);
    let f = va.f;
    let ser = |recs: &[(u32, crate::table::Rec)]| {
        let mut tw = Vec::new();
        tw.extend_from_slice(&(recs.len() as u64).to_le_bytes());
        let mut buf = [0u8; crate::table::REC_LEN];
        for (i, r) in recs {
            crate::table::serialize_rec(*i, r, &mut buf);
            tw.extend_from_slice(&buf);
        }
        tw
    };
    let honest: Vec<(u32, crate::table::Rec)> = va.idx.iter().copied().zip(va.recs.iter().copied()).collect();
    assert!(read_table(&mut Reader::new(SliceSource::new(&ser(&honest))), f, 8, &zh).is_ok());
    let mut dup = honest.clone();
    dup.insert(2, dup[2]);
    assert_eq!(read_table(&mut Reader::new(SliceSource::new(&ser(&dup))), f, 8, &zh).err(), Some(Reject::TableStructure));
    let mut stale = honest.clone();
    stale[0].1.exit = 100; // exit ≤ E
    assert_eq!(read_table(&mut Reader::new(SliceSource::new(&ser(&stale))), f, 8, &zh).err(), Some(Reject::TableStructure));
    let mut bad_slashed = ser(&honest);
    bad_slashed[8 + 128] = 2;
    assert_eq!(read_table(&mut Reader::new(SliceSource::new(&bad_slashed)), f, 8, &zh).err(), Some(Reject::TableStructure));
    // drop a member: structurally fine, but A differs (L3 rejects against the head)
    let mut drop = honest.clone();
    drop.remove(3);
    let (_, ad) = read_table(&mut Reader::new(SliceSource::new(&ser(&drop))), f, 8, &zh).unwrap();
    assert_ne!(ad, view_acc(&va, &zh).unwrap());
}

#[test]
fn sha_stream_matches_reference() {
    use sha2::Digest;
    let data: Vec<u8> = (0..3000u32).map(|i| (i * 7 + 3) as u8).collect();
    for n in [0usize, 1, 55, 56, 63, 64, 65, 119, 120, 128, 129, 1023, 1024, 1025, 2999] {
        let want: [u8; 32] = sha2::Sha256::digest(&data[..n]).into();
        let mut st = crate::sha::Stream::new();
        // uneven splits
        let (a, b) = data[..n].split_at(n / 3);
        st.update(a);
        st.update(b);
        assert_eq!(st.finish(), want, "n={n}");
    }
    let a = [1u8; 32];
    let b = [2u8; 32];
    let mut c = [0u8; 64];
    c[..32].copy_from_slice(&a);
    c[32..].copy_from_slice(&b);
    let want: [u8; 32] = sha2::Sha256::digest(c).into();
    assert_eq!(h64(&a, &b), want);
}


#[test]
fn indices_root_packed_equals_per_index() {
    let zh = Zh::new();
    for n in [1usize, 3, 4, 5, 31, 32, 33, 1029] {
        let le: Vec<u8> = (0..n as u64).flat_map(|i| (i * 3 + 1).to_le_bytes()).collect();
        let mut a = IndicesRoot::new();
        for e in le.chunks(8) {
            a.push_le(e).unwrap();
        }
        let mut b = IndicesRoot::new();
        // uneven runs
        let cut = (n / 3) * 8;
        b.push_packed(&le[..cut]).unwrap();
        b.push_packed(&le[cut..]).unwrap();
        assert_eq!(a.finish(&zh).unwrap(), b.finish(&zh).unwrap(), "n={n}");
    }
}

#[test]
fn view_rule_v12_age_bound() {
    use crate::viewpolicy::{transfer_before_link, Phi, A_VIEW};
    let c = |e: u64| (e, [e as u8; 32]);
    assert_eq!(A_VIEW, 6);
    // V_init = 90 (σ = 90), C0 = 100
    let mut phi = Phi::new(c(90), c(100));
    // age 101 − 90 = 11 > 6, newest Φ = C0 (100 > 90) ⇒ must switch
    assert_eq!(transfer_before_link(&phi, c(90), 90, 101), Some(c(100)));
    // view 100 (σ 100): age 6 ⇒ keep; age 7 with nothing newer than the view ⇒ keep
    assert_eq!(transfer_before_link(&phi, c(100), 100, 106), None);
    assert_eq!(transfer_before_link(&phi, c(100), 100, 107), None);
    // 1-finality adds 101; non-adjacent links do not
    phi.after_link(2, c(101), c(102));
    phi.after_link(3, c(102), c(104));
    assert_eq!(transfer_before_link(&phi, c(100), 100, 107), Some(c(101)));
    // age measured from the view *state* epoch: σ = 99 (empty first slot) ⇒ t = 106 is age 7 ⇒ switch
    assert_eq!(transfer_before_link(&phi, c(100), 99, 106), Some(c(101)));
    assert_eq!(transfer_before_link(&phi, c(100), 100, 106), None);
}

#[test]
fn new_non_member_pubkey_unchecked_member_checked() {
    // V1.1 §2.2.1: a new validator that is not a member under E_b is never key-checked; a new member is.
    let zh = Zh::new();
    let (ea, eb) = (100u64, 103u64);
    let (a, mut b) = base();
    let mut bad = val(NV + 2, 50); // exited before E_b ⇒ non-member
    bad.pubkey = [0u8; 48];
    bad.pubkey[0] = 0x80; // x = 0: not on the curve
    b.push(bad);
    let va = rebind_view(&a, ea, &zh);
    let w = diff_wit(&a, &b, eb, &changed(&a, &b), &zh);
    let vb = diff(&mut Reader::new(SliceSource::new(&w)), &va, facts(&b, eb, &zh), 8, &zh).unwrap();
    assert!(vb.get((NV + 2) as u32).is_none());
    // same key on a new *member* ⇒ Pubkey
    let mut b2 = b.clone();
    b2.last_mut().unwrap().exit_epoch = FAR_FUTURE_EPOCH;
    let w = diff_wit(&a, &b2, eb, &changed(&a, &b2), &zh);
    assert_eq!(diff(&mut Reader::new(SliceSource::new(&w)), &va, facts(&b2, eb, &zh), 8, &zh).err(), Some(Reject::Pubkey));
}

#[test]
fn drift_boundary_one_gwei_with_p_act_and_consolidation() {
    // §2.4 V1.1: inflow = dep + P_act + Δ·(ae + (bc − ae)); boundary exact to 1 gwei
    let zh = Zh::new();
    let (a, _) = base();
    let mut v = rebind_view(&a, 100, &zh);
    v.p_act = 32_000_000_000 * 3;
    v.f.dep_btc = 7;
    v.f.exit_btc = 11;
    v.f.cons_btc = 13;
    let w = v.w_at(102).unwrap();
    let (inflow, outflow) = crate::link::drift_e(&v, w, 2).unwrap();
    let (ae, bc) = churn_e(w);
    assert_eq!(inflow, 7 + v.p_act + 2 * (ae + (bc - ae)));
    assert_eq!(outflow, 11 + 13 + 2 * bc);
    let t = 8500u16;
    let need = (t as u128 * (w + inflow) + 10_000 * outflow).div_ceil(10_000);
    assert!(threshold_holds(need, w, inflow, outflow, t).unwrap());
    assert!(!threshold_holds(need - 1, w, inflow, outflow, t).unwrap());
}

#[test]
fn v111_segment_same_root_and_strict_bound() {
    use crate::viewpolicy::segment;
    let r = [7u8; 32];
    let other = [8u8; 32];
    // same root: holds regardless of slots (whole-epoch empty slots, (e,R) → (e+1,R)), nothing opened
    assert_eq!(segment((100, r), &r, 100 * 32 - 5), Ok(None));
    // different root with b.slot ≤ start_slot(a.epoch): rejected
    assert_eq!(segment((100, r), &other, 100 * 32), Err(Reject::Descendant));
    assert_eq!(segment((100, r), &other, 100 * 32 - 1), Err(Reject::Descendant));
    // window: start < slot ≤ start + 8192
    assert_eq!(segment((100, r), &other, 100 * 32 + 1), Ok(Some(3200)));
    assert_eq!(segment((100, r), &other, 100 * 32 + 8192), Ok(Some(3200)));
    assert_eq!(segment((100, r), &other, 100 * 32 + 8193), Err(Reject::Descendant));
}

#[test]
fn v111_same_root_view_transfer_is_empty_diff_with_eviction() {
    // views (100, R) → (103, R): same registry, O = ∅; records with exit ≤ 103 are evicted by the new epoch
    let zh = Zh::new();
    let (a, _) = base();
    let va = rebind_view(&a, 100, &zh);
    assert!(va.get(4).is_some()); // exit 102 > 100
    let fb = facts(&a, 103, &zh);
    let w = diff_wit(&a, &a, 103, &[], &zh);
    let vb = diff(&mut Reader::new(SliceSource::new(&w)), &va, fb, 8, &zh).unwrap();
    assert!(vb.get(4).is_none());
    assert_eq!(vb.idx, rebind_view(&a, 103, &zh).idx);
}

#[test]
fn v111_drift_uses_view_state_epoch() {
    // σ(V) = V.epoch − 1 (first slot of V.epoch empty): Δ_d = Δ + 1 ⇒ larger inflow / outflow; an S that passes
    // with Δ (checkpoint epoch) fails by 1 gwei with Δ_d
    let zh = Zh::new();
    let (a, _) = base();
    let v = rebind_view(&a, 100, &zh);
    let t = 102u64;
    let w = v.w_at(t).unwrap();
    let (i1, o1) = crate::link::drift_e(&v, w, t - 100).unwrap();
    let (i2, o2) = crate::link::drift_e(&v, w, t - 99).unwrap();
    assert!(i2 > i1 && o2 > o1);
    let need = |i: u128, o: u128| (8500u128 * (w + i) + 10_000 * o).div_ceil(10_000);
    let s = need(i2, o2) - 1;
    assert!(s >= need(i1, o1));
    assert!(threshold_holds(s, w, i1, o1, 8500).unwrap());
    assert!(!threshold_holds(s, w, i2, o2, 8500).unwrap());
}

fn att_bytes(indices: &[u64], data: &AttData, sig: &Signature) -> Vec<u8> {
    let mut w = Vec::new();
    w.extend_from_slice(&(indices.len() as u32).to_le_bytes());
    for i in indices {
        w.extend_from_slice(&i.to_le_bytes());
    }
    w.extend_from_slice(&data.slot.to_le_bytes());
    w.extend_from_slice(&data.index.to_le_bytes());
    w.extend_from_slice(&data.beacon_block_root);
    w.extend_from_slice(&data.source.0.to_le_bytes());
    w.extend_from_slice(&data.source.1);
    w.extend_from_slice(&data.target.0.to_le_bytes());
    w.extend_from_slice(&data.target.1);
    w.extend_from_slice(&sig.compress());
    w.extend_from_slice(&sig.serialize()[96..]);
    w
}

#[test]
fn zero_weight_participants_v12() {
    // members inactive at t (pending: act = FAR; exited: exit ≤ t) join the aggregate with zero weight; a
    // non-member signer rejects the whole proof (P-23)
    let zh = Zh::new();
    let (mut a, _) = base();
    a[6].exit_epoch = 101; // member under E = 100, exited at t = 101
    let v = rebind_view(&a, 100, &zh);
    let gvr = [3u8; 32];
    let fv = [6, 0, 0, 0];
    let src = (100u64, [1u8; 32]);
    let tgt = (101u64, [2u8; 32]);
    let data = AttData { slot: 101 * 32 + 3, index: 0, beacon_block_root: [9u8; 32], source: src, target: tgt };
    let msg = signing_root(&data.root(&zh), &attester_domain(&fv, &gvr));
    let signers = |ix: &[u64]| {
        let sigs: Vec<Signature> = ix.iter().map(|&i| sk(i + 1).sign(&msg, DST, &[])).collect();
        let refs: Vec<&Signature> = sigs.iter().collect();
        blst::min_pk::AggregateSignature::aggregate(&refs, true).unwrap().to_signature()
    };
    let run = |ix: &[u64]| {
        let mut w = Vec::new();
        w.extend_from_slice(&1u32.to_le_bytes());
        w.extend_from_slice(&att_bytes(ix, &data, &signers(ix)));
        crate::link::verify_link(&mut Reader::new(SliceSource::new(&w)), &v, src, tgt, &fv, &gvr, 6667, &zh, &mut crate::run::NoMeter)
    };
    // index 5 is pending (act = FAR), index 6 exited at t: both zero weight
    let ix: Vec<u64> = (0..NV).filter(|&i| i != 3 && i != 4).collect();
    let out = run(&ix).unwrap();
    let active: u128 = ix.iter().filter(|&&i| i != 5 && i != 6).map(|&i| a[i as usize].effective_balance as u128).sum();
    assert_eq!(out.s, active);
    // a non-member (index 3 exited long ago) ⇒ reject
    let mut bad = ix.clone();
    bad.push(3);
    bad.sort_unstable();
    assert_eq!(run(&bad).err(), Some(Reject::Inactive));
}

#[test]
fn lmax_hard_bound_on_view() {
    // V1.2 §2.1.2 item 3: with no newer Φ point the view is kept; links are accepted while t − V.epoch ≤ L_max
    let zh = Zh::new();
    let (a, _) = base();
    let v = rebind_view(&a, 100, &zh); // L_max = 8 in these fixtures
    assert!(v.w_at(108).is_ok());
    assert_eq!(v.w_at(109), Err(Reject::View));
    assert_eq!(v.w_at(100), Err(Reject::View));
}

#[test]
fn reimb_recipient_echo_v122() {
    // P3-B V1.2.2 §3.1: PV = statement bytes 0..402 ‖ reimb_recipient 402..434, copied verbatim
    use crate::pv::{with_reimb_recipient, Pv, PV_BASE_LEN, PV_LEN, PV_VERSION};
    let pv = Pv { prev_checkpoint_epoch: 7, links_verified: 2, finality_rule: 1, ..Default::default() };
    let base = pv.encode();
    assert_eq!(base.len(), PV_BASE_LEN);
    assert_eq!(base[0], PV_VERSION);
    let r: [u8; 32] = core::array::from_fn(|i| 0xA0 ^ i as u8);
    let full = with_reimb_recipient(&base, &r);
    assert_eq!(full.len(), PV_LEN);
    assert_eq!(&full[..PV_BASE_LEN], &base[..]);
    assert_eq!(&full[PV_BASE_LEN..], &r[..]);
    // all-zero recipient (volunteer) echoes as all-zero
    let z = with_reimb_recipient(&base, &[0u8; 32]);
    assert_eq!(&z[..PV_BASE_LEN], &base[..]);
    assert!(z[PV_BASE_LEN..].iter().all(|&b| b == 0));
}

#[test]
fn run_guest_reads_recipient_before_witness() {
    // the recipient never reaches the statement: same witness ⇒ same verdict with any recipient
    use crate::run::{run, run_guest, NoMeter, MAGIC};
    let mut w = Vec::new();
    w.extend_from_slice(MAGIC);
    w.extend_from_slice(&[0u8; 5]); // truncated params
    let base = run(SliceSource::new(&w)).err();
    assert!(base.is_some());
    for r in [[0u8; 32], [0xFFu8; 32]] {
        let mut gi = r.to_vec();
        gi.extend_from_slice(&w);
        assert_eq!(run_guest(SliceSource::new(&gi), &mut NoMeter).err(), base);
    }
    // input shorter than the recipient ⇒ Input
    assert_eq!(run_guest(SliceSource::new(&[1u8; 31]), &mut NoMeter).err(), Some(Reject::Input));
    // a recipient followed by nothing: the witness magic is missing ⇒ Input
    assert_eq!(run_guest(SliceSource::new(&[0u8; 32]), &mut NoMeter).err(), Some(Reject::Input));
}
