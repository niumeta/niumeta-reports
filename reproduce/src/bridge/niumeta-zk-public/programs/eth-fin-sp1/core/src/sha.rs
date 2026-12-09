//! SHA-256 (FIPS 180-4). Inside the SP1 guest the compression function is the `SHA_EXTEND` / `SHA_COMPRESS`
//! precompile called directly (M0e §3.2 lesson: the patched `sha2` streaming path costs ~330 instructions per block);
//! natively a portable software compression function is used. Both produce the standard digest.

pub type State = [u64; 8];

pub const IV: State = [
    0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a, 0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19,
];

#[cfg(target_os = "zkvm")]
mod imp {
    use super::State;

    #[repr(align(64))]
    struct W([u64; 64]);

    /// Message schedule of the constant padding block of a 64-byte message (0x80, zeros, bit length 512).
    static mut PADW: W = W([0u64; 64]);
    static mut PAD_INIT: bool = false;

    /// Message-schedule buffer reused across calls (the guest is single-threaded); words 16..64 are always
    /// overwritten by `SHA_EXTEND`, so it is never re-zeroed.
    static mut WBUF: W = W([0u64; 64]);

    #[inline(always)]
    pub fn compress(st: &mut State, block: &[u8]) {
        let b: &[u8; 64] = block.try_into().unwrap();
        unsafe {
            let w = &mut *core::ptr::addr_of_mut!(WBUF);
            for i in 0..16 {
                w.0[i] = ((b[4 * i] as u64) << 24)
                    | ((b[4 * i + 1] as u64) << 16)
                    | ((b[4 * i + 2] as u64) << 8)
                    | (b[4 * i + 3] as u64);
            }
            sp1_lib::syscall_sha256_extend(&mut w.0);
            sp1_lib::syscall_sha256_compress(&mut w.0, st);
        }
    }

    /// Compress the padding block of a 64-byte message (schedule precomputed once; the guest is single-threaded).
    #[inline(always)]
    pub fn compress_pad64(st: &mut State) {
        unsafe {
            let p = &mut *core::ptr::addr_of_mut!(PADW);
            if !*core::ptr::addr_of!(PAD_INIT) {
                p.0 = [0u64; 64];
                p.0[0] = 0x8000_0000;
                p.0[15] = 512;
                sp1_lib::syscall_sha256_extend(&mut p.0);
                *core::ptr::addr_of_mut!(PAD_INIT) = true;
            }
            sp1_lib::syscall_sha256_compress(&mut p.0, st);
        }
    }
}

#[cfg(not(target_os = "zkvm"))]
mod imp {
    use super::State;

    const K: [u32; 64] = [
        0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5, 0xd807aa98,
        0x12835b01, 0x243185be, 0x550c7dc3, 0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174, 0xe49b69c1, 0xefbe4786,
        0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da, 0x983e5152, 0xa831c66d, 0xb00327c8,
        0xbf597fc7, 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967, 0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13,
        0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85, 0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3, 0xd192e819,
        0xd6990624, 0xf40e3585, 0x106aa070, 0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a,
        0x5b9cca4f, 0x682e6ff3, 0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208, 0x90befffa, 0xa4506ceb, 0xbef9a3f7,
        0xc67178f2,
    ];

    pub fn compress(st: &mut State, block: &[u8]) {
        let mut w = [0u32; 64];
        for i in 0..16 {
            w[i] = u32::from_be_bytes([block[4 * i], block[4 * i + 1], block[4 * i + 2], block[4 * i + 3]]);
        }
        for i in 16..64 {
            let s0 = w[i - 15].rotate_right(7) ^ w[i - 15].rotate_right(18) ^ (w[i - 15] >> 3);
            let s1 = w[i - 2].rotate_right(17) ^ w[i - 2].rotate_right(19) ^ (w[i - 2] >> 10);
            w[i] = w[i - 16].wrapping_add(s0).wrapping_add(w[i - 7]).wrapping_add(s1);
        }
        let mut v = [0u32; 8];
        for i in 0..8 {
            v[i] = st[i] as u32;
        }
        let [mut a, mut b, mut c, mut d, mut e, mut f, mut g, mut h] = v;
        for i in 0..64 {
            let s1 = e.rotate_right(6) ^ e.rotate_right(11) ^ e.rotate_right(25);
            let ch = (e & f) ^ (!e & g);
            let t1 = h.wrapping_add(s1).wrapping_add(ch).wrapping_add(K[i]).wrapping_add(w[i]);
            let s0 = a.rotate_right(2) ^ a.rotate_right(13) ^ a.rotate_right(22);
            let maj = (a & b) ^ (a & c) ^ (b & c);
            let t2 = s0.wrapping_add(maj);
            h = g;
            g = f;
            f = e;
            e = d.wrapping_add(t1);
            d = c;
            c = b;
            b = a;
            a = t1.wrapping_add(t2);
        }
        for (i, x) in [a, b, c, d, e, f, g, h].into_iter().enumerate() {
            st[i] = (st[i] as u32).wrapping_add(x) as u64;
        }
    }

    pub fn compress_pad64(st: &mut State) {
        let mut blk = [0u8; 64];
        blk[0] = 0x80;
        blk[62] = 0x02; // 512 bits
        compress(st, &blk);
    }
}

pub use imp::compress;

fn out(st: &State) -> [u8; 32] {
    let mut o = [0u8; 32];
    for i in 0..8 {
        o[4 * i..4 * i + 4].copy_from_slice(&(st[i] as u32).to_be_bytes());
    }
    o
}

/// SHA-256 of the 64-byte message `a ‖ b` (SSZ inner node).
#[inline(always)]
pub fn hash2(a: &[u8; 32], b: &[u8; 32]) -> [u8; 32] {
    let mut blk = [0u8; 64];
    blk[..32].copy_from_slice(a);
    blk[32..].copy_from_slice(b);
    let mut st = IV;
    imp::compress(&mut st, &blk);
    imp::compress_pad64(&mut st);
    out(&st)
}

/// Streaming SHA-256.
#[derive(Clone)]
pub struct Sha256 {
    st: State,
    buf: [u8; 64],
    n: usize,
    len: u64,
}

impl Default for Sha256 {
    fn default() -> Self {
        Self::new()
    }
}

impl Sha256 {
    pub fn new() -> Self {
        Sha256 { st: IV, buf: [0u8; 64], n: 0, len: 0 }
    }

    pub fn update(&mut self, mut d: &[u8]) {
        self.len = self.len.wrapping_add(d.len() as u64);
        if self.n > 0 {
            let k = core::cmp::min(64 - self.n, d.len());
            self.buf[self.n..self.n + k].copy_from_slice(&d[..k]);
            self.n += k;
            d = &d[k..];
            if self.n < 64 {
                return;
            }
            imp::compress(&mut self.st, &self.buf);
            self.n = 0;
        }
        while d.len() >= 64 {
            imp::compress(&mut self.st, &d[..64]);
            d = &d[64..];
        }
        if !d.is_empty() {
            self.buf[..d.len()].copy_from_slice(d);
            self.n = d.len();
        }
    }

    pub fn finalize(mut self) -> [u8; 32] {
        let bits = self.len.wrapping_mul(8);
        let mut pad = [0u8; 72];
        pad[0] = 0x80;
        let padlen = if self.n < 56 { 56 - self.n } else { 120 - self.n };
        pad[padlen..padlen + 8].copy_from_slice(&bits.to_be_bytes());
        let total_before = self.len;
        self.update(&pad[..padlen + 8]);
        self.len = total_before;
        debug_assert_eq!(self.n, 0);
        out(&self.st)
    }
}

pub fn sha256(d: &[u8]) -> [u8; 32] {
    let mut h = Sha256::new();
    h.update(d);
    h.finalize()
}
