//! Raw beacon-API JSON (blocks, committees, light-client bootstrap). Untrusted; converted to IndexedAttestations.

use niumeta_eth_fin_r0_core::ssz::{
    checkpoint_root, chunk_u64, indexed_attestation_root, merkle_small, mix_len, AttData,
    IndicesRoot, Zh,
};
use serde_json::Value;
use std::collections::{BTreeMap, HashMap};
use std::path::Path;

pub fn hex32(v: &Value) -> [u8; 32] {
    hexn::<32>(v)
}
pub fn hexn<const N: usize>(v: &Value) -> [u8; N] {
    let s = v.as_str().expect("hex string");
    let b = hex::decode(s.trim_start_matches("0x")).expect("hex");
    b.try_into().expect("hex length")
}
pub fn hexv(v: &Value) -> Vec<u8> {
    hex::decode(v.as_str().expect("hex").trim_start_matches("0x")).expect("hex")
}
pub fn num(v: &Value) -> u64 {
    v.as_str().expect("numeric string").parse().expect("u64")
}

pub fn load_json(p: &Path) -> Value {
    serde_json::from_slice(&std::fs::read(p).unwrap_or_else(|e| panic!("{}: {e}", p.display()))).expect("json")
}

/// slot → committees ordered by index
pub fn load_committees(dir: &Path, epoch: u64) -> HashMap<u64, Vec<Vec<u64>>> {
    let v = load_json(&dir.join(format!("committees_e{epoch}.json")));
    let mut m: HashMap<u64, BTreeMap<u64, Vec<u64>>> = HashMap::new();
    for c in v["data"].as_array().unwrap() {
        let vals = c["validators"].as_array().unwrap().iter().map(num).collect();
        m.entry(num(&c["slot"])).or_default().insert(num(&c["index"]), vals);
    }
    m.into_iter().map(|(s, b)| (s, b.into_values().collect())).collect()
}

/// An IndexedAttestation as given to the guest.
#[derive(Clone, Debug)]
pub struct IndexedAtt {
    pub indices: Vec<u64>,
    pub data: AttData,
    pub sig: [u8; 96],
}

impl IndexedAtt {
    /// hash_tree_root (same SSZ as the guest; host only uses it for ordering)
    pub fn leaf(&self, zh: &Zh) -> [u8; 32] {
        let mut ir = IndicesRoot::new();
        for i in &self.indices {
            ir.push_le(&i.to_le_bytes()).unwrap();
        }
        indexed_attestation_root(&ir.finish(zh).unwrap(), &self.data, &self.sig, zh)
    }
}

fn data_of(d: &Value) -> AttData {
    AttData {
        slot: num(&d["slot"]),
        index: num(&d["index"]),
        beacon_block_root: hex32(&d["beacon_block_root"]),
        source: (num(&d["source"]["epoch"]), hex32(&d["source"]["root"])),
        target: (num(&d["target"]["epoch"]), hex32(&d["target"]["root"])),
    }
}

/// All on-chain (Electra-format) attestations with `data.target.epoch == t`, from blocks of epochs t and t+1,
/// converted to IndexedAttestations (deduplicated).
pub fn link_attestations(dir: &Path, t: u64, committees: &HashMap<u64, Vec<Vec<u64>>>) -> Vec<IndexedAtt> {
    let mut out: Vec<IndexedAtt> = Vec::new();
    let mut seen = std::collections::HashSet::new();
    for slot in t * 32..(t + 2) * 32 {
        let p = dir.join("blocks").join(format!("{slot}.json"));
        if !p.exists() {
            continue;
        }
        let b = load_json(&p);
        for a in b["data"]["message"]["body"]["attestations"].as_array().unwrap() {
            let data = data_of(&a["data"]);
            if data.target.0 != t {
                continue;
            }
            let cbits = hexv(&a["committee_bits"]);
            let abits = hexv(&a["aggregation_bits"]);
            let comms = committees.get(&data.slot).expect("committees for slot");
            let mut members: Vec<u64> = Vec::new();
            for (ci, c) in comms.iter().enumerate() {
                if cbits[ci / 8] >> (ci % 8) & 1 == 1 {
                    members.extend_from_slice(c);
                }
            }
            // bitlist: highest set bit is the length delimiter
            let nbits = abits.len() * 8 - 1 - abits.last().unwrap().leading_zeros() as usize;
            assert_eq!(nbits, members.len(), "aggregation_bits length");
            let mut idx: Vec<u64> = (0..nbits).filter(|&k| abits[k / 8] >> (k % 8) & 1 == 1).map(|k| members[k]).collect();
            idx.sort_unstable();
            idx.dedup();
            let ia = IndexedAtt { indices: idx, data, sig: hexn::<96>(&a["signature"]) };
            let key = (ia.indices.clone(), ia.data, ia.sig);
            if seen.insert(key) {
                out.push(ia);
            }
        }
    }
    out
}

/// Execution header fields of a light-client bootstrap, as body-subtree leaves (17 fields, depth 5) plus the
/// `execution_branch` (siblings of gindex 25 inside the body).
pub struct ExecProof {
    pub leaves: Vec<[u8; 32]>,
    pub branch: Vec<[u8; 32]>,
    pub body_root: [u8; 32],
    pub block_number: u64,
    pub block_hash: [u8; 32],
    pub state_root: [u8; 32],
}

fn c32(b: &[u8]) -> [u8; 32] {
    let mut c = [0u8; 32];
    c[..b.len()].copy_from_slice(b);
    c
}

pub fn exec_from_bootstrap(v: &Value, zh: &Zh) -> ExecProof {
    let h = &v["data"]["header"];
    let e = &h["execution"];
    let bloom = hexv(&e["logs_bloom"]);
    let bloom_chunks: Vec<[u8; 32]> = bloom.chunks(32).map(c32).collect();
    let extra = hexv(&e["extra_data"]);
    let extra_root = mix_len(&if extra.is_empty() { [0u8; 32] } else { c32(&extra) }, extra.len() as u64);
    let bf: u128 = e["base_fee_per_gas"].as_str().unwrap().parse().unwrap();
    let mut base_fee = [0u8; 32];
    base_fee[..16].copy_from_slice(&bf.to_le_bytes());
    let leaves = vec![
        hex32(&e["parent_hash"]),
        c32(&hexv(&e["fee_recipient"])),
        hex32(&e["state_root"]),
        hex32(&e["receipts_root"]),
        merkle_small(&bloom_chunks, 3, zh),
        hex32(&e["prev_randao"]),
        chunk_u64(num(&e["block_number"])),
        chunk_u64(num(&e["gas_limit"])),
        chunk_u64(num(&e["gas_used"])),
        chunk_u64(num(&e["timestamp"])),
        extra_root,
        base_fee,
        hex32(&e["block_hash"]),
        hex32(&e["transactions_root"]),
        hex32(&e["withdrawals_root"]),
        chunk_u64(num(&e["blob_gas_used"])),
        chunk_u64(num(&e["excess_blob_gas"])),
    ];
    let branch: Vec<[u8; 32]> = h["execution_branch"].as_array().unwrap().iter().map(hex32).collect();
    ExecProof {
        body_root: hex32(&h["beacon"]["body_root"]),
        block_number: num(&e["block_number"]),
        block_hash: hex32(&e["block_hash"]),
        state_root: hex32(&e["state_root"]),
        leaves,
        branch,
    }
}

#[allow(dead_code)]
pub fn cp_root(e: u64, r: &[u8; 32]) -> [u8; 32] {
    checkpoint_root(e, r)
}
