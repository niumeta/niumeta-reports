//! Host-side Fulu (and Electra, 37 fields) `BeaconState` SSZ parsing and merkleization. Untrusted: the computed
//! root is checked against the block header's `state_root`, and every value handed to the guest is re-checked there.

use crate::tree::Tree;
use niumeta_eth_fin_r0_core::sha::h64;
use niumeta_eth_fin_r0_core::ssz::{
    chunk_u64, depth_of, fork_root, merkle_small, mix_len, pubkey_root, sig_root, Header, Validator, Zh,
    VALIDATORS_DEPTH, VALIDATOR_SSZ_LEN,
};

#[derive(Clone, Copy)]
enum F {
    Fixed(usize),
    Var,
}

// Electra fields 0..=36, Fulu adds 37 (proposer_lookahead, 512 B)
const SCHEMA: [F; 38] = [
    F::Fixed(8),
    F::Fixed(32),
    F::Fixed(8),
    F::Fixed(16),
    F::Fixed(112),
    F::Fixed(262144),
    F::Fixed(262144),
    F::Var,
    F::Fixed(72),
    F::Var,
    F::Fixed(8),
    F::Var,
    F::Var,
    F::Fixed(2097152),
    F::Fixed(65536),
    F::Var,
    F::Var,
    F::Fixed(1),
    F::Fixed(40),
    F::Fixed(40),
    F::Fixed(40),
    F::Var,
    F::Fixed(24624),
    F::Fixed(24624),
    F::Var,
    F::Fixed(8),
    F::Fixed(8),
    F::Var,
    F::Fixed(8),
    F::Fixed(8),
    F::Fixed(8),
    F::Fixed(8),
    F::Fixed(8),
    F::Fixed(8),
    F::Var,
    F::Var,
    F::Var,
    F::Fixed(512),
];

fn le64(b: &[u8]) -> u64 {
    u64::from_le_bytes(b[..8].try_into().unwrap())
}
fn le32(b: &[u8]) -> u32 {
    u32::from_le_bytes(b[..4].try_into().unwrap())
}
fn c32(b: &[u8]) -> [u8; 32] {
    let mut c = [0u8; 32];
    c[..b.len()].copy_from_slice(b);
    c
}

/// Chunks of packed bytes (zero padded).
fn pack(b: &[u8]) -> Vec<[u8; 32]> {
    b.chunks(32).map(c32).collect()
}

fn list_root(chunks: Vec<[u8; 32]>, depth: u32, len: u64, zh: &Zh) -> [u8; 32] {
    mix_len(&Tree::new(chunks, depth, zh).root(), len)
}

/// Parsed state with field roots.
#[allow(dead_code)]
pub struct State {
    pub raw: Vec<u8>,
    pub slot: u64,
    pub gvr: [u8; 32],
    pub fork_prev: [u8; 4],
    pub fork_cur: [u8; 4],
    pub fork_epoch: u64,
    pub field_roots: Vec<[u8; 32]>,
    pub top: Tree,
    pub block_roots: Tree,
    pub n: u64,
    /// validator leaves tree (depth 40, data root)
    pub vtree: Tree,
    val_off: usize,
    pub dep_btc: u64,
    pub exit_btc: u64,
    pub cons_btc: u64,
    pub root: [u8; 32],
}

impl State {
    pub fn load(raw: Vec<u8>, zh: &Zh) -> Self {
        let nfields = SCHEMA.len();
        // fixed part positions
        let mut pos = Vec::with_capacity(nfields);
        let mut at = 0usize;
        for f in SCHEMA.iter() {
            pos.push(at);
            at += match f {
                F::Fixed(n) => *n,
                F::Var => 4,
            };
        }
        let fixed_end = at;
        let var_idx: Vec<usize> = (0..nfields).filter(|&i| matches!(SCHEMA[i], F::Var)).collect();
        let offs: Vec<usize> = var_idx.iter().map(|&i| le32(&raw[pos[i]..]) as usize).collect();
        assert_eq!(offs[0], fixed_end, "first offset");
        let region = |k: usize| -> &[u8] {
            let s = offs[k];
            let e = if k + 1 < offs.len() { offs[k + 1] } else { raw.len() };
            &raw[s..e]
        };
        let fixed = |i: usize| -> &[u8] {
            let n = match SCHEMA[i] {
                F::Fixed(n) => n,
                F::Var => 4,
            };
            &raw[pos[i]..pos[i] + n]
        };
        let var = |i: usize| -> &[u8] { region(var_idx.iter().position(|&x| x == i).unwrap()) };

        let mut roots = vec![[0u8; 32]; nfields];
        // 0..2
        roots[0] = chunk_u64(le64(fixed(0)));
        let gvr: [u8; 32] = fixed(1).try_into().unwrap();
        roots[1] = gvr;
        let slot = le64(fixed(2));
        roots[2] = chunk_u64(slot);
        let fk = fixed(3);
        let fork_prev: [u8; 4] = fk[0..4].try_into().unwrap();
        let fork_cur: [u8; 4] = fk[4..8].try_into().unwrap();
        let fork_epoch = le64(&fk[8..16]);
        roots[3] = fork_root(&fork_prev, &fork_cur, fork_epoch);
        let hb = fixed(4);
        roots[4] = Header {
            slot: le64(&hb[0..]),
            proposer_index: le64(&hb[8..]),
            parent_root: hb[16..48].try_into().unwrap(),
            state_root: hb[48..80].try_into().unwrap(),
            body_root: hb[80..112].try_into().unwrap(),
        }
        .root(zh);
        let block_roots = Tree::new(pack(fixed(5)), 13, zh);
        roots[5] = block_roots.root();
        roots[6] = Tree::new(pack(fixed(6)), 13, zh).root();
        let hr = var(7);
        roots[7] = list_root(pack(hr), 24, (hr.len() / 32) as u64, zh);
        let ed = |b: &[u8]| merkle_small(&[c32(&b[0..32]), chunk_u64(le64(&b[32..40])), c32(&b[40..72])], 2, zh);
        roots[8] = ed(fixed(8));
        let votes = var(9);
        roots[9] = list_root(votes.chunks(72).map(ed).collect(), 11, (votes.len() / 72) as u64, zh);
        roots[10] = chunk_u64(le64(fixed(10)));
        let vals = var(11);
        assert_eq!(vals.len() % VALIDATOR_SSZ_LEN, 0);
        let n = (vals.len() / VALIDATOR_SSZ_LEN) as u64;
        let vleaves: Vec<[u8; 32]> = vals
            .chunks(VALIDATOR_SSZ_LEN)
            .map(|c| Validator::decode(c.try_into().unwrap()).unwrap().root(zh))
            .collect();
        let vtree = Tree::new(vleaves, VALIDATORS_DEPTH, zh);
        roots[11] = mix_len(&vtree.root(), n);
        let bal = var(12);
        roots[12] = list_root(pack(bal), 38, (bal.len() / 8) as u64, zh);
        roots[13] = Tree::new(pack(fixed(13)), 16, zh).root();
        roots[14] = Tree::new(pack(fixed(14)), 11, zh).root();
        for i in [15, 16] {
            let p = var(i);
            roots[i] = list_root(pack(p), 35, p.len() as u64, zh);
        }
        roots[17] = c32(fixed(17));
        for i in [18, 19, 20] {
            let c = fixed(i);
            roots[i] = h64(&chunk_u64(le64(c)), &c[8..40].try_into().unwrap());
        }
        let is = var(21);
        roots[21] = list_root(pack(is), 38, (is.len() / 8) as u64, zh);
        for i in [22, 23] {
            let sc = fixed(i);
            let pks: Vec<[u8; 32]> = sc[..512 * 48].chunks(48).map(pubkey_root).collect();
            roots[i] = h64(&Tree::new(pks, 9, zh).root(), &pubkey_root(&sc[512 * 48..]));
        }
        roots[24] = exec_header_root(var(24), zh);
        roots[25] = chunk_u64(le64(fixed(25)));
        roots[26] = chunk_u64(le64(fixed(26)));
        let hs = var(27);
        roots[27] = list_root(hs.chunks(64).map(|c| h64(&c32(&c[..32]), &c32(&c[32..]))).collect(), 24, (hs.len() / 64) as u64, zh);
        for i in 28..=33 {
            roots[i] = chunk_u64(le64(fixed(i)));
        }
        let pd = var(34);
        roots[34] = list_root(
            pd.chunks(192)
                .map(|c| {
                    merkle_small(
                        &[pubkey_root(&c[0..48]), c32(&c[48..80]), chunk_u64(le64(&c[80..])), sig_root(c[88..184].try_into().unwrap(), zh), chunk_u64(le64(&c[184..]))],
                        3,
                        zh,
                    )
                })
                .collect(),
            27,
            (pd.len() / 192) as u64,
            zh,
        );
        let pw = var(35);
        roots[35] = list_root(
            pw.chunks(24).map(|c| merkle_small(&[chunk_u64(le64(c)), chunk_u64(le64(&c[8..])), chunk_u64(le64(&c[16..]))], 2, zh)).collect(),
            27,
            (pw.len() / 24) as u64,
            zh,
        );
        let pc = var(36);
        roots[36] = list_root(pc.chunks(16).map(|c| h64(&chunk_u64(le64(c)), &chunk_u64(le64(&c[8..])))).collect(), 18, (pc.len() / 16) as u64, zh);
        roots[37] = Tree::new(pack(fixed(37)), 4, zh).root();
        let mut padded = roots.clone();
        padded.resize(64, [0u8; 32]);
        let top = Tree::new(padded, 6, zh);
        let root = top.root();
        let dep_btc = le64(fixed(29));
        let exit_btc = le64(fixed(30));
        let cons_btc = le64(fixed(32));
        let val_off = offs[var_idx.iter().position(|&x| x == 11).unwrap()];
        State {
            raw,
            slot,
            gvr,
            fork_prev,
            fork_cur,
            fork_epoch,
            field_roots: roots,
            top,
            block_roots,
            n,
            vtree,
            val_off,
            dep_btc,
            exit_btc,
            cons_btc,
            root,
        }
    }

    /// Raw SSZ of validator `i`.
    pub fn validator_raw(&self, i: u64) -> &[u8; VALIDATOR_SSZ_LEN] {
        let s = self.val_off + i as usize * VALIDATOR_SSZ_LEN;
        self.raw[s..s + VALIDATOR_SSZ_LEN].try_into().unwrap()
    }
    pub fn validator(&self, i: u64) -> Validator {
        Validator::decode(self.validator_raw(i)).unwrap()
    }
    pub fn data_root(&self) -> [u8; 32] {
        self.vtree.root()
    }
    /// Node of the state tree at gindex `g` (top 6 levels or inside block_roots).
    pub fn node(&self, g: u64, zh: &Zh) -> [u8; 32] {
        let d = depth_of(g);
        if d <= 6 {
            return self.top.node(g, zh);
        }
        let sub = g >> (d - 6);
        assert_eq!(sub, 69, "only block_roots subtree supported");
        let local = (1u64 << (d - 6)) | (g & ((1u64 << (d - 6)) - 1));
        self.block_roots.node(local, zh)
    }
}

/// Deneb+ `ExecutionPayloadHeader` root from SSZ bytes.
fn exec_header_root(b: &[u8], zh: &Zh) -> [u8; 32] {
    let mut f: Vec<[u8; 32]> = Vec::with_capacity(17);
    f.push(c32(&b[0..32]));
    f.push(c32(&b[32..52]));
    f.push(c32(&b[52..84]));
    f.push(c32(&b[84..116]));
    f.push(Tree::new(pack(&b[116..372]), 3, zh).root());
    f.push(c32(&b[372..404]));
    for k in 0..4 {
        f.push(chunk_u64(le64(&b[404 + 8 * k..])));
    }
    let xo = le32(&b[436..]) as usize;
    let extra = &b[xo..];
    let base_fee = c32(&b[440..472]);
    let block_hash = c32(&b[472..504]);
    let tx_root = c32(&b[504..536]);
    let wd_root = c32(&b[536..568]);
    let blob_used = le64(&b[568..]);
    let excess = le64(&b[576..]);
    assert_eq!(xo, 584);
    f.push(list_root(pack(extra), 0, extra.len() as u64, zh));
    f.push(base_fee);
    f.push(block_hash);
    f.push(tx_root);
    f.push(wd_root);
    f.push(chunk_u64(blob_used));
    f.push(chunk_u64(excess));
    merkle_small(&f, 5, zh)
}
