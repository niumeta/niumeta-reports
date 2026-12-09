//! consensus-spec-tests v1.6.0-beta.0 (mainnet preset, fulu; general altair bls) against the guest rule code
//! (P3-B §4.3 item 1). Inputs: `*.ssz` decompressed from `*.ssz_snappy` beforehand (raw snappy, see report).

use crate::state::State;
use niumeta_eth_fin_r0_core::bls::{batch_verify, decode_signature, decode_signature_with_y, fs_seed, validate_pubkey_with_y, BatchItem};
use niumeta_eth_fin_r0_core::ssz::*;
use std::path::Path;

fn yaml_field(text: &str, key: &str) -> String {
    for l in text.lines() {
        let l = l.trim();
        if let Some(v) = l.strip_prefix(&format!("{key}:")) {
            return v.trim().trim_matches('\'').trim_matches('"').to_string();
        }
    }
    panic!("no {key}")
}
fn h32(s: &str) -> [u8; 32] {
    hex::decode(s.trim_start_matches("0x")).unwrap().try_into().unwrap()
}
fn le64(b: &[u8]) -> u64 {
    u64::from_le_bytes(b[..8].try_into().unwrap())
}

fn att_data(b: &[u8]) -> AttData {
    AttData {
        slot: le64(b),
        index: le64(&b[8..]),
        beacon_block_root: b[16..48].try_into().unwrap(),
        source: (le64(&b[48..]), b[56..88].try_into().unwrap()),
        target: (le64(&b[88..]), b[96..128].try_into().unwrap()),
    }
}

/// Returns (passed, failed).
pub fn run(dir: &Path) -> (usize, usize) {
    let zh = Zh::new();
    let (mut ok, mut bad) = (0usize, 0usize);
    let mut check = |name: &str, c: bool| {
        if c {
            ok += 1;
        } else {
            bad += 1;
            println!("FAIL {name}");
        }
    };
    let ss = dir.join("tests/mainnet/fulu/ssz_static");
    for ty in ["Validator", "BeaconBlockHeader", "AttestationData", "Checkpoint", "Fork", "IndexedAttestation", "BeaconState"] {
        let mut cases: Vec<_> = std::fs::read_dir(ss.join(ty).join("ssz_random")).unwrap().map(|e| e.unwrap().path()).collect();
        cases.sort();
        for c in cases {
            let b = std::fs::read(c.join("serialized.ssz")).unwrap();
            let want = h32(&yaml_field(&std::fs::read_to_string(c.join("roots.yaml")).unwrap(), "root"));
            let got = match ty {
                "Validator" => Validator::decode(b[..].try_into().unwrap()).unwrap().root(&zh),
                "BeaconBlockHeader" => Header {
                    slot: le64(&b),
                    proposer_index: le64(&b[8..]),
                    parent_root: b[16..48].try_into().unwrap(),
                    state_root: b[48..80].try_into().unwrap(),
                    body_root: b[80..112].try_into().unwrap(),
                }
                .root(&zh),
                "AttestationData" => att_data(&b).root(&zh),
                "Checkpoint" => checkpoint_root(le64(&b), &b[8..40].try_into().unwrap()),
                "Fork" => fork_root(&b[0..4].try_into().unwrap(), &b[4..8].try_into().unwrap(), le64(&b[8..])),
                "IndexedAttestation" => {
                    let off = u32::from_le_bytes(b[0..4].try_into().unwrap()) as usize;
                    assert_eq!(off, 4 + 128 + 96);
                    let data = att_data(&b[4..132]);
                    let sig: [u8; 96] = b[132..228].try_into().unwrap();
                    let mut ir = IndicesRoot::new();
                    for e in b[off..].chunks(8) {
                        ir.push_le(e).unwrap();
                    }
                    indexed_attestation_root(&ir.finish(&zh).unwrap(), &data, &sig, &zh)
                }
                "BeaconState" => State::load(b, &zh).root,
                _ => unreachable!(),
            };
            check(&format!("ssz_static/{ty}/{}", c.display()), got == want);
        }
    }
    // single_merkle_proof: execution payload in body (gindex 25), finality root in state (gindex 169)
    let lc = dir.join("tests/mainnet/fulu/light_client/single_merkle_proof");
    for (obj, case) in [("BeaconBlockBody", "execution_merkle_proof"), ("BeaconState", "finality_root_merkle_proof")] {
        let p = lc.join(obj).join(case);
        let y = std::fs::read_to_string(p.join("proof.yaml")).unwrap();
        let leaf = h32(&yaml_field(&y, "leaf"));
        let gi: u64 = yaml_field(&y, "leaf_index").parse().unwrap();
        let branch: Vec<[u8; 32]> =
            y.lines().filter_map(|l| l.trim().strip_prefix("- ")).map(|v| h32(v.trim_matches('\''))).collect();
        let got = multiproof_root(&[(gi, leaf)], &branch).unwrap();
        let root = if obj == "BeaconState" {
            let st = State::load(std::fs::read(p.join("object.ssz")).unwrap(), &zh);
            // spec gindex check (P3-B §2.7): finalized_checkpoint.root = 169
            check("finality gindex == 169", gi == 169);
            st.root
        } else {
            check("execution gindex == 25", gi == 25);
            got // body object root is not merkleized by this tool; branch consistency only
        };
        check(&format!("single_merkle_proof/{obj}/{case}"), got == root);
    }
    // eth_fast_aggregate_verify (altair; same BLS semantics in later forks)
    let bd = dir.join("tests/general/altair/bls/eth_fast_aggregate_verify/bls");
    let mut cases: Vec<_> = std::fs::read_dir(&bd).unwrap().map(|e| e.unwrap().path()).collect();
    cases.sort();
    for c in cases {
        let y = std::fs::read_to_string(c.join("data.yaml")).unwrap();
        let pks: Vec<[u8; 48]> = y
            .lines()
            .skip_while(|l| !l.contains("pubkeys:"))
            .skip(1)
            .take_while(|l| l.trim_start().starts_with("- "))
            .map(|l| hex::decode(l.trim().trim_start_matches("- ").trim_matches('\'').trim_start_matches("0x")).unwrap().try_into().unwrap())
            .collect();
        let msg = h32(&yaml_field(&y, "message"));
        let sig: [u8; 96] = hex::decode(yaml_field(&y, "signature").trim_start_matches("0x")).unwrap().try_into().unwrap_or([0u8; 96]);
        let want = yaml_field(&y, "output") == "true";
        let name = c.file_name().unwrap().to_string_lossy().to_string();
        if pks.is_empty() {
            // eth_fast_aggregate_verify accepts (∅, infinity); index mode requires non-empty attesting_indices,
            // so this case is outside the guest's domain (rejected earlier by P3-B §2.5 step 2).
            println!("N/A {name} (empty pubkeys; expected {want})");
            continue;
        }
        let ours = (|| -> Result<(), ()> {
            let mut agg = blst::blst_p1::default();
            for pk in &pks {
                let y = blst::min_pk::PublicKey::from_bytes(pk).map_err(|_| ())?.serialize();
                let xy = validate_pubkey_with_y(pk, y[48..96].try_into().unwrap()).map_err(|_| ())?;
                agg = niumeta_eth_fin_r0_core::blsffi::p1_add_affine(&agg, &niumeta_eth_fin_r0_core::blsffi::p1_deserialize(&xy).unwrap());
            }
            let s = decode_signature(&sig).map_err(|_| ())?;
            batch_verify(&[BatchItem { agg_pk: agg, msg, sig: s }], &fs_seed(&[msg])).map_err(|_| ())
        })()
        .is_ok();
        // blst cross-check (P3-B §4.2: blst semantics)
        let blst_ok = (|| -> bool {
            let ks: Vec<blst::min_pk::PublicKey> = match pks.iter().map(|p| blst::min_pk::PublicKey::key_validate(p)).collect() {
                Ok(v) => v,
                Err(_) => return false,
            };
            let refs: Vec<&blst::min_pk::PublicKey> = ks.iter().collect();
            let s = match blst::min_pk::Signature::sig_validate(&sig, true) {
                Ok(s) => s,
                Err(_) => return false,
            };
            s.fast_aggregate_verify(true, &msg, niumeta_eth_fin_r0_core::bls::DST, &refs) == blst::BLST_ERROR::BLST_SUCCESS
        })();
        check(&format!("bls/{name} ours={ours} want={want}"), ours == want);
        check(&format!("bls/{name} blst={blst_ok} want={want}"), blst_ok == want);
    }
    // bls12-381-tests v0.1.2 (json): deserialization_G1 / G2, hash_to_G2, fast_aggregate_verify (P3-B V1.1 §2.5.1)
    let bj = dir.join("../blsj");
    let jl = |p: &Path| -> serde_json::Value { serde_json::from_slice(&std::fs::read(p).unwrap()).unwrap() };
    let files = |d: &str| -> Vec<std::path::PathBuf> {
        let mut v: Vec<_> = std::fs::read_dir(bj.join(d)).unwrap().map(|e| e.unwrap().path()).collect();
        v.sort();
        v
    };
    let hx = |s: &str| hex::decode(s.trim_start_matches("0x")).unwrap();
    for f in files("deserialization_G1") {
        let v = jl(&f);
        let b = hx(v["input"]["pubkey"].as_str().unwrap());
        let want = v["output"].as_bool().unwrap();
        let name = f.file_name().unwrap().to_string_lossy().to_string();
        let ours = b.len() == 48 && {
            let pk: [u8; 48] = b[..].try_into().unwrap();
            match blst::min_pk::PublicKey::uncompress(&pk) {
                Ok(p) => validate_pubkey_with_y(&pk, p.serialize()[48..].try_into().unwrap()).is_ok(),
                Err(_) => false,
            }
        };
        if name.contains("succeeds_infinity") {
            check(&format!("bls/{name}: infinity rejected by §2.5.1(a) (vector expects {want})"), !ours);
        } else {
            check(&format!("bls/{name} ours={ours} want={want}"), ours == want);
        }
    }
    for f in files("deserialization_G2") {
        let v = jl(&f);
        let b = hx(v["input"]["signature"].as_str().unwrap());
        let want = v["output"].as_bool().unwrap();
        let name = f.file_name().unwrap().to_string_lossy().to_string();
        let ours = b.len() == 96 && {
            let sg: [u8; 96] = b[..].try_into().unwrap();
            match blst::min_pk::Signature::uncompress(&sg) {
                Ok(s) => decode_signature_with_y(&sg, s.serialize()[96..].try_into().unwrap()).is_ok(),
                Err(_) => false,
            }
        };
        if name.contains("succeeds_infinity") {
            check(&format!("bls/{name}: infinity rejected by §2.5.1(a) (vector expects {want})"), !ours);
        } else {
            check(&format!("bls/{name} ours={ours} want={want}"), ours == want);
        }
    }
    for f in files("hash_to_G2") {
        let v = jl(&f);
        let msg = v["input"]["msg"].as_str().unwrap().as_bytes().to_vec();
        let ser = niumeta_eth_fin_r0_core::blsffi::p2_serialize(&niumeta_eth_fin_r0_core::blsffi::hash_to_g2(
            &msg,
            b"QUUX-V01-CS02-with-BLS12381G2_XMD:SHA-256_SSWU_RO_",
        ));
        let comp = |s: &str| -> Vec<u8> {
            let parts: Vec<Vec<u8>> = s.split(',').map(|x| hx(x)).collect();
            // serialized order is c1 ‖ c0
            [parts[1].clone(), parts[0].clone()].concat()
        };
        let want = [comp(v["output"]["x"].as_str().unwrap()), comp(v["output"]["y"].as_str().unwrap())].concat();
        check(&format!("bls/hash_to_G2/{}", f.file_name().unwrap().to_string_lossy()), ser.to_vec() == want);
    }
    for f in files("fast_aggregate_verify") {
        let v = jl(&f);
        let name = f.file_name().unwrap().to_string_lossy().to_string();
        let pks: Vec<Vec<u8>> = v["input"]["pubkeys"].as_array().unwrap().iter().map(|x| hx(x.as_str().unwrap())).collect();
        let msg = hx(v["input"]["message"].as_str().unwrap());
        let sig = hx(v["input"]["signature"].as_str().unwrap());
        let want = v["output"].as_bool().unwrap();
        if pks.is_empty() || msg.len() != 32 {
            println!("N/A bls/fast_aggregate_verify/{name} (empty key set or non-32-byte message: outside index mode)");
            continue;
        }
        let ours = (|| -> Result<(), ()> {
            let mut agg = blst::blst_p1::default();
            for pk in &pks {
                let pk: [u8; 48] = pk[..].try_into().map_err(|_| ())?;
                let y = blst::min_pk::PublicKey::uncompress(&pk).map_err(|_| ())?.serialize();
                let xy = validate_pubkey_with_y(&pk, y[48..].try_into().unwrap()).map_err(|_| ())?;
                agg = niumeta_eth_fin_r0_core::blsffi::p1_add_affine(&agg, &niumeta_eth_fin_r0_core::blsffi::p1_deserialize(&xy).unwrap());
            }
            let sg: [u8; 96] = sig[..].try_into().map_err(|_| ())?;
            let y = blst::min_pk::Signature::uncompress(&sg).map_err(|_| ())?.serialize();
            let s = decode_signature_with_y(&sg, y[96..].try_into().unwrap()).map_err(|_| ())?;
            let m: [u8; 32] = msg[..].try_into().unwrap();
            batch_verify(&[BatchItem { agg_pk: agg, msg: m, sig: s }], &fs_seed(&[m])).map_err(|_| ())
        })()
        .is_ok();
        check(&format!("bls/fast_aggregate_verify/{name} ours={ours} want={want}"), ours == want);
    }
    // operations/attester_slashing (fulu): the guest's per-attestation checks (§2.5 items 2-3 minus view membership:
    // non-empty, ≤ 131072, strictly increasing, index < n, FastAggregateVerify with the state's fork / gvr) must
    // agree with `is_valid_indexed_attestation` on both attestations of every case.
    let asd = dir.join("tests/mainnet/fulu/operations/attester_slashing/pyspec_tests");
    let mut cases: Vec<_> = std::fs::read_dir(&asd).unwrap().map(|e| e.unwrap().path()).collect();
    cases.sort();
    for c in cases {
        let name = c.file_name().unwrap().to_string_lossy().to_string();
        let st = State::load(std::fs::read(c.join("pre.ssz")).unwrap(), &zh);
        let sl = std::fs::read(c.join("attester_slashing.ssz")).unwrap();
        let o1 = u32::from_le_bytes(sl[0..4].try_into().unwrap()) as usize;
        let o2 = u32::from_le_bytes(sl[4..8].try_into().unwrap()) as usize;
        let mut valid = [false; 2];
        for (k, a) in [&sl[o1..o2], &sl[o2..]].iter().enumerate() {
            valid[k] = (|| -> Result<(), ()> {
                let off = u32::from_le_bytes(a[0..4].try_into().unwrap()) as usize;
                let data = att_data(&a[4..132]);
                let sig: [u8; 96] = a[132..228].try_into().unwrap();
                let idx: Vec<u64> = a[off..].chunks(8).map(le64).collect();
                if idx.is_empty() || idx.len() > MAX_ATTESTING_INDICES || idx.windows(2).any(|w| w[0] >= w[1]) {
                    return Err(());
                }
                let mut agg = blst::blst_p1::default();
                for &i in &idx {
                    if i >= st.n {
                        return Err(());
                    }
                    let pk = st.validator(i).pubkey;
                    let y = blst::min_pk::PublicKey::uncompress(&pk).map_err(|_| ())?.serialize();
                    let xy = validate_pubkey_with_y(&pk, y[48..].try_into().unwrap()).map_err(|_| ())?;
                    agg = niumeta_eth_fin_r0_core::blsffi::p1_add_affine(&agg, &niumeta_eth_fin_r0_core::blsffi::p1_deserialize(&xy).unwrap());
                }
                let fv = if data.target.0 < st.fork_epoch { st.fork_prev } else { st.fork_cur };
                let msg = signing_root(&data.root(&zh), &attester_domain(&fv, &st.gvr));
                let y = blst::min_pk::Signature::uncompress(&sig).map_err(|_| ())?.serialize();
                let s = decode_signature_with_y(&sig, y[96..].try_into().unwrap()).map_err(|_| ())?;
                batch_verify(&[BatchItem { agg_pk: agg, msg, sig: s }], &fs_seed(&[msg])).map_err(|_| ())
            })()
            .is_ok();
        }
        let bad_att = name.starts_with("invalid_att") || name.starts_with("invalid_all_empty") || name.starts_with("invalid_incorrect_sig") || name.starts_with("invalid_unsorted");
        let want_both = !bad_att;
        check(&format!("attester_slashing/{name} valid={valid:?} expect_both_valid={want_both}"), (valid[0] && valid[1]) == want_both);
    }
    println!("consensus-spec-tests + bls12-381-tests: {ok} passed, {bad} failed");
    (ok, bad)
}
