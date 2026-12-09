//! UNTRUSTED host side: SSZ BeaconState (Electra 37 / Fulu 38 fields) parsing and field roots, written to
//! consensus-specs. The host self-checks the computed state root against `header.state_root` from the beacon API.

use eth_fin_sp1_core::sha::hash2;
use eth_fin_sp1_core::ssz::{self, Header, Validator, Zh, H, VALIDATOR_LEN, Z};

pub fn le64(b: &[u8]) -> u64 {
    u64::from_le_bytes(b[..8].try_into().unwrap())
}

#[allow(dead_code)]
pub struct State {
    pub raw: Vec<u8>,
    pub fields: [H; 64],
    pub nfields: usize,
    pub slot: u64,
    pub fork: ([u8; 4], [u8; 4], u64),
    /// byte range of the validators list inside `raw`
    pub vals: (usize, usize),
    /// byte range of block_roots
    pub block_roots: (usize, usize),
    /// validators list data root ρ (R = mix_in_length(ρ, n))
    pub rho: H,
}

impl State {
    pub fn n(&self) -> u64 {
        ((self.vals.1 - self.vals.0) / VALIDATOR_LEN) as u64
    }
    pub fn validators(&self) -> &[u8] {
        &self.raw[self.vals.0..self.vals.1]
    }
    pub fn validator(&self, i: u64) -> &[u8] {
        let s = self.vals.0 + i as usize * VALIDATOR_LEN;
        &self.raw[s..s + VALIDATOR_LEN]
    }
    pub fn root(&self) -> H {
        let mut f = self.fields;
        ssz::merkle_pow2(&mut f)
    }
    pub fn block_root_at(&self, k: usize) -> H {
        let s = self.block_roots.0 + 32 * k;
        self.raw[s..s + 32].try_into().unwrap()
    }
    /// Merkle branch (13 siblings) of block_roots[k] inside the Vector[Root, 8192].
    pub fn block_roots_branch(&self, k: usize) -> Vec<H> {
        let mut layer: Vec<H> = (0..8192).map(|i| self.block_root_at(i)).collect();
        let mut idx = k;
        let mut br = Vec::new();
        while layer.len() > 1 {
            br.push(layer[idx ^ 1]);
            layer = layer.chunks(2).map(|c| hash2(&c[0], &c[1])).collect();
            idx >>= 1;
        }
        br
    }
}

fn pk_root(pk: &[u8]) -> H {
    let mut b = Z;
    b[..16].copy_from_slice(&pk[32..48]);
    hash2(pk[0..32].try_into().unwrap(), &b)
}

fn list_of_roots(roots: &[H], depth: u32, len: u64, zh: &Zh) -> H {
    let flat: Vec<u8> = roots.iter().flat_map(|r| r.iter().copied()).collect();
    ssz::mix_len(&ssz::merkleize_bytes(&flat, depth, zh).unwrap(), len)
}

fn container(leaves: &[H]) -> H {
    let n = leaves.len().next_power_of_two();
    let mut v = leaves.to_vec();
    v.resize(n, Z);
    ssz::merkle_pow2(&mut v)
}

fn htr_eth1(b: &[u8]) -> H {
    container(&[b[0..32].try_into().unwrap(), ssz::chunk_bytes(&b[32..40]), b[40..72].try_into().unwrap()])
}

fn htr_sync_committee(b: &[u8], zh: &Zh) -> H {
    let pks: Vec<H> = (0..512).map(|i| pk_root(&b[48 * i..48 * i + 48])).collect();
    let flat: Vec<u8> = pks.iter().flat_map(|r| r.iter().copied()).collect();
    let v = ssz::merkleize_bytes(&flat, 9, zh).unwrap();
    hash2(&v, &pk_root(&b[512 * 48..513 * 48]))
}

/// ExecutionPayloadHeader (Deneb+) field chunks (17 → padded to 32) — also the ExecutionPayload field roots.
pub fn exec_header_fields(b: &[u8], zh: &Zh) -> Vec<H> {
    let off = u32::from_le_bytes(b[436..440].try_into().unwrap()) as usize;
    let extra = &b[off..];
    let mut f: Vec<H> = vec![
        b[0..32].try_into().unwrap(),
        ssz::chunk_bytes(&b[32..52]),
        b[52..84].try_into().unwrap(),
        b[84..116].try_into().unwrap(),
        ssz::merkleize_bytes(&b[116..372], 3, zh).unwrap(),
        b[372..404].try_into().unwrap(),
        ssz::chunk_bytes(&b[404..412]),
        ssz::chunk_bytes(&b[412..420]),
        ssz::chunk_bytes(&b[420..428]),
        ssz::chunk_bytes(&b[428..436]),
        ssz::mix_len(&ssz::merkleize_bytes(extra, 0, zh).unwrap(), extra.len() as u64),
        b[440..472].try_into().unwrap(),
        b[472..504].try_into().unwrap(),
        b[504..536].try_into().unwrap(),
        b[536..568].try_into().unwrap(),
        ssz::chunk_bytes(&b[568..576]),
        ssz::chunk_bytes(&b[576..584]),
    ];
    f.resize(32, Z);
    f
}

fn packed_list(b: &[u8], depth: u32, len: u64, zh: &Zh) -> H {
    ssz::mix_len(&ssz::merkleize_bytes(b, depth, zh).unwrap(), len)
}

pub fn parse_state(raw: Vec<u8>, fulu: bool, zh: &Zh) -> State {
    // fixed sizes; 0 = variable (4-byte offset)
    let mut sizes: Vec<usize> = vec![
        8, 32, 8, 16, 112, 262_144, 262_144, 0, 72, 0, 8, 0, 0, 2_097_152, 65_536, 0, 0, 1, 40, 40, 40, 0, 24_624, 24_624,
        0, 8, 8, 0, 8, 8, 8, 8, 8, 8, 0, 0, 0,
    ];
    if fulu {
        sizes.push(512);
    }
    let nf = sizes.len();
    let mut pos = 0usize;
    let mut fixed_at = vec![0usize; nf];
    let mut var_off: Vec<(usize, usize)> = Vec::new(); // (field, offset)
    for (i, &s) in sizes.iter().enumerate() {
        fixed_at[i] = pos;
        if s == 0 {
            var_off.push((i, u32::from_le_bytes(raw[pos..pos + 4].try_into().unwrap()) as usize));
            pos += 4;
        } else {
            pos += s;
        }
    }
    assert_eq!(var_off[0].1, pos, "first offset == fixed part length");
    let mut range = vec![(0usize, 0usize); nf];
    for (i, &s) in sizes.iter().enumerate() {
        if s != 0 {
            range[i] = (fixed_at[i], fixed_at[i] + s);
        }
    }
    for k in 0..var_off.len() {
        let end = if k + 1 < var_off.len() { var_off[k + 1].1 } else { raw.len() };
        range[var_off[k].0] = (var_off[k].1, end);
    }
    let g = |i: usize| &raw[range[i].0..range[i].1];
    let mut fields = [Z; 64];
    let rho: H;
    fields[0] = ssz::chunk_bytes(g(0));
    fields[1] = g(1).try_into().unwrap();
    fields[2] = ssz::chunk_bytes(g(2));
    let fk = g(3);
    let fork = (fk[0..4].try_into().unwrap(), fk[4..8].try_into().unwrap(), le64(&fk[8..16]));
    fields[3] = ssz::htr_fork(&fork.0, &fork.1, fork.2);
    let hb = g(4);
    fields[4] = ssz::htr_header(
        &Header {
            slot: le64(&hb[0..8]),
            proposer_index: le64(&hb[8..16]),
            parent_root: hb[16..48].try_into().unwrap(),
            state_root: hb[48..80].try_into().unwrap(),
            body_root: hb[80..112].try_into().unwrap(),
        },
        zh,
    );
    fields[5] = ssz::merkleize_bytes(g(5), 13, zh).unwrap();
    fields[6] = ssz::merkleize_bytes(g(6), 13, zh).unwrap();
    fields[7] = packed_list(g(7), 24, (g(7).len() / 32) as u64, zh);
    fields[8] = htr_eth1(g(8));
    let votes: Vec<H> = g(9).chunks(72).map(htr_eth1).collect();
    fields[9] = list_of_roots(&votes, 11, votes.len() as u64, zh);
    fields[10] = ssz::chunk_bytes(g(10));
    {
        let v = g(11);
        assert_eq!(v.len() % VALIDATOR_LEN, 0);
        let mut st = ssz::Stream::new();
        for c in v.chunks(VALIDATOR_LEN) {
            st.push(Validator::new(c).unwrap().htr());
        }
        rho = st.finish(40, zh).unwrap();
        fields[11] = ssz::mix_len(&rho, (v.len() / VALIDATOR_LEN) as u64);
    }
    fields[12] = packed_list(g(12), 38, (g(12).len() / 8) as u64, zh);
    fields[13] = ssz::merkleize_bytes(g(13), 16, zh).unwrap();
    fields[14] = ssz::merkleize_bytes(g(14), 11, zh).unwrap();
    fields[15] = packed_list(g(15), 35, g(15).len() as u64, zh);
    fields[16] = packed_list(g(16), 35, g(16).len() as u64, zh);
    fields[17] = ssz::chunk_bytes(g(17));
    for i in 18..21 {
        let c = g(i);
        fields[i] = ssz::htr_checkpoint(le64(&c[0..8]), &c[8..40].try_into().unwrap());
    }
    fields[21] = packed_list(g(21), 38, (g(21).len() / 8) as u64, zh);
    fields[22] = htr_sync_committee(g(22), zh);
    fields[23] = htr_sync_committee(g(23), zh);
    fields[24] = container(&exec_header_fields(g(24), zh)[..17]);
    fields[25] = ssz::chunk_bytes(g(25));
    fields[26] = ssz::chunk_bytes(g(26));
    let hs: Vec<H> = g(27).chunks(64).map(|c| hash2(&c[0..32].try_into().unwrap(), &c[32..64].try_into().unwrap())).collect();
    fields[27] = list_of_roots(&hs, 24, hs.len() as u64, zh);
    for i in 28..34 {
        fields[i] = ssz::chunk_bytes(g(i));
    }
    let pd: Vec<H> = g(34)
        .chunks(192)
        .map(|c| {
            container(&[
                pk_root(&c[0..48]),
                c[48..80].try_into().unwrap(),
                ssz::chunk_bytes(&c[80..88]),
                ssz::htr_bytes96(&c[88..184].try_into().unwrap()),
                ssz::chunk_bytes(&c[184..192]),
            ])
        })
        .collect();
    fields[34] = list_of_roots(&pd, 27, pd.len() as u64, zh);
    let pw: Vec<H> = g(35)
        .chunks(24)
        .map(|c| container(&[ssz::chunk_bytes(&c[0..8]), ssz::chunk_bytes(&c[8..16]), ssz::chunk_bytes(&c[16..24])]))
        .collect();
    fields[35] = list_of_roots(&pw, 27, pw.len() as u64, zh);
    let pc: Vec<H> = g(36).chunks(16).map(|c| hash2(&ssz::chunk_bytes(&c[0..8]), &ssz::chunk_bytes(&c[8..16]))).collect();
    fields[36] = list_of_roots(&pc, 18, pc.len() as u64, zh);
    if fulu {
        fields[37] = ssz::merkleize_bytes(g(37), 4, zh).unwrap();
    }
    let slot = le64(g(2));
    let vals = range[11];
    let block_roots = range[5];
    State { raw, fields, nfields: nf, slot, fork, vals, block_roots, rho }
}
