//! SHA-256 (FIPS 180-4). In the guest `sha2` is the RISC Zero accelerated fork (P3-B §4.2). Its compress takes
//! a fast path only for 4-byte-aligned blocks, so the hot Merkle-node hash [`h64`] builds its two blocks in an
//! aligned buffer and makes a single accelerator call.

use sha2::compress256;
use sha2::digest::generic_array::GenericArray;

const IV: [u32; 8] = [
    0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a, 0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19,
];


type Block = GenericArray<u8, sha2::digest::consts::U64>;

#[inline]
fn out(st: &[u32; 8]) -> [u8; 32] {
    let mut o = [0u8; 32];
    for i in 0..8 {
        o[4 * i..4 * i + 4].copy_from_slice(&st[i].to_be_bytes());
    }
    o
}

#[repr(C, align(4))]
struct Two([Block; 2]);

/// SHA-256 of the 64-byte concatenation `a ‖ b` (SSZ / binary Merkle inner node): one two-block accelerator call.
#[inline]
pub fn h64(a: &[u8; 32], b: &[u8; 32]) -> [u8; 32] {
    let mut t = Two([Block::default(); 2]);
    t.0[0][..32].copy_from_slice(a);
    t.0[0][32..].copy_from_slice(b);
    t.0[1][0] = 0x80;
    t.0[1][62] = 0x02; // bit length 512 = 0x0200
    let mut st = IV;
    compress256(&mut st, &t.0);
    out(&st)
}

/// Streaming SHA-256 (bulk data: the accelerated `sha2` digest path measured faster than an aligned-copy stream,
/// see the status doc; Merkle nodes use [`h64`]).
#[derive(Clone)]
pub struct Stream(sha2::Sha256);

impl Stream {
    /// New stream.
    pub fn new() -> Self {
        use sha2::Digest;
        Self(sha2::Sha256::new())
    }
    /// Absorb.
    #[inline]
    pub fn update(&mut self, b: &[u8]) {
        use sha2::Digest;
        self.0.update(b);
    }
    /// Finish.
    pub fn finish(self) -> [u8; 32] {
        use sha2::Digest;
        self.0.finalize().into()
    }
}

impl Default for Stream {
    fn default() -> Self {
        Self::new()
    }
}

/// SHA-256 of the concatenation of `parts`.
pub fn sha(parts: &[&[u8]]) -> [u8; 32] {
    let mut s = Stream::new();
    for p in parts {
        s.update(p);
    }
    s.finish()
}
