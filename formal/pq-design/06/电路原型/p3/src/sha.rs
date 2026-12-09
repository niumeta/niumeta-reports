use crate::airs::*; use p3_field::PrimeField64; use p3_matrix::dense::RowMajorMatrix; use num_bigint::BigUint;
fn primes(n: usize) -> Vec<u32> { (2u32..).filter(|x| (2..*x).take_while(|d| d * d <= *x).all(|d| x % d != 0)).take(n).collect() }
fn root(p: u32, k: u32) -> u64 { let v = (BigUint::from(p) << (64 * k as usize)).nth_root(k); let b = v.to_u64_digits(); b[0] } // 小数部分 64 位
pub fn consts() -> ([u64; 80], [u64; 8]) { let p = primes(80); (std::array::from_fn(|i| root(p[i], 3)), std::array::from_fn(|i| root(p[i], 2))) }
pub struct Blk { pub init: [u64; 8], pub msg: [u8; 128] }
fn sched(m: &[u8; 128]) -> Vec<u64> { let mut w: Vec<u64> = (0..16).map(|i| u64::from_be_bytes(m[8 * i..8 * i + 8].try_into().unwrap())).collect();
    for t in 16..100 { let (a, b) = (w[t - 15], w[t - 2]); w.push((b.rotate_right(19) ^ b.rotate_right(61) ^ (b >> 6)).wrapping_add(w[t - 7]).wrapping_add(a.rotate_right(1) ^ a.rotate_right(8) ^ (a >> 7)).wrapping_add(w[t - 16])); } w }
fn states(k: &[u64; 80], b: &Blk) -> Vec<[u64; 8]> { let w = sched(&b.msg); let mut v = vec![b.init]; for t in 0..80 { let [a, bb, c, d, e, f, g, h] = v[t];
    let t1 = h.wrapping_add(e.rotate_right(14) ^ e.rotate_right(18) ^ e.rotate_right(41)).wrapping_add((e & f) ^ (!e & g)).wrapping_add(k[t]).wrapping_add(w[t]); let t2 = (a.rotate_right(28) ^ a.rotate_right(34) ^ a.rotate_right(39)).wrapping_add((a & bb) ^ (a & c) ^ (bb & c)); v.push([t1.wrapping_add(t2), a, bb, c, d.wrapping_add(t1), e, f, g]); } v }
pub fn comp(k: &[u64; 80], b: &Blk) -> [u64; 8] { let s = states(k, b)[80]; std::array::from_fn(|i| s[i].wrapping_add(b.init[i])) }
pub fn be(h: &[u64; 8]) -> [u8; 64] { let mut o = [0; 64]; for i in 0..8 { o[8 * i..8 * i + 8].copy_from_slice(&h[i].to_be_bytes()); } o }
fn pad(b: &[u8], total: usize) -> [u8; 128] { let mut m = [0; 128]; m[..b.len()].copy_from_slice(b); m[b.len()] = 0x80; m[120..].copy_from_slice(&(8 * total as u64).to_be_bytes()); m }
pub const DST: &[u8] = b"HashToGroup-OPRFV1-\x00-ristretto255-SHA512\x28";
#[derive(Clone, Copy)] pub enum By { K, Bus(usize, i64) }
/// 三块：b0 的第二块、b1、Finalize；返回 (uni, W, 迹)。x_off：输入里私有部分的起点
pub fn build<F: PrimeField64>(inp: &[u8], x_off: usize, u: &[u8; 32]) -> ([u8; 64], [u8; 64], T<F>, RowMajorMatrix<F>) {
    let (k, iv) = consts(); let h0 = comp(&k, &Blk { init: iv, msg: [0; 128] }); let n = inp.len();
    let ma = [inp, &[0, 64, 0], DST].concat(); let a = Blk { init: h0, msg: pad(&ma, 128 + ma.len()) }; let b0 = be(&comp(&k, &a));
    let mb = [&b0[..], &[1], DST].concat(); let b = Blk { init: iv, msg: pad(&mb, mb.len()) }; let uni = be(&comp(&k, &b));
    let mc = [&[0, n as u8], inp, &[0, 32], u, b"Finalize"].concat(); let c = Blk { init: iv, msg: pad(&mc, mc.len()) }; let w = be(&comp(&k, &c));
    let mut src = [[By::K; 128]; 3]; for j in x_off..n { src[0][j] = By::Bus(j - x_off, 1); src[2][2 + j] = By::Bus(j - x_off, -1); } for j in 0..64 { src[1][j] = By::Bus(500 + j, -1); } for j in 0..32 { src[2][n + 4 + j] = By::Bus(2000 + j, -1); }
    let mut pre = F::zero_vec(256 * SHP); let mut tr = F::zero_vec(256 * SHW); let f = |x: u64| F::from_u64(x); let lm = |x: u64, i: usize| (x >> (16 * i)) & 0xffff;
    for (bi, bl) in [&a, &b, &c].into_iter().enumerate() { let st = states(&k, bl); let ws = sched(&bl.msg);
        for r in 0..81 { let row = 81 * bi + r; let p = &mut pre[row * SHP..][..SHP]; let t = &mut tr[row * SHW..][..SHW]; let s = st[r];
            if r == 0 { p[0] = F::ONE; } if r < 80 { p[1] = F::ONE; for i in 0..4 { p[5 + i] = f(lm(k[r], i)); } } else { p[2] = F::ONE; }
            if r == 0 || r == 80 { for w in 0..8 { for i in 0..4 { p[9 + 4 * w + i] = f(lm(bl.init[w], i)); } } }
            if r < 16 { for j in 0..8 { let q = 8 * r + j; match src[bi][q] { By::K => { p[41 + 3 * j] = F::ONE; p[42 + 3 * j] = f(bl.msg[q] as u64); } By::Bus(a, s) => { p[42 + 3 * j] = f(a as u64); p[43 + 3 * j] = F::from_i64(s); } } } }
            for (w, x) in [s[0], s[1], s[2], s[4], s[5], s[6]].into_iter().enumerate() { for i in 0..64 { t[64 * w + i] = f((x >> i) & 1); } } for i in 0..4 { t[384 + i] = f(lm(s[3], i)); t[388 + i] = f(lm(s[7], i)); }
            for (w, x) in [ws[r], ws[r + 1], ws[r + 14]].into_iter().enumerate() { for i in 0..64 { t[392 + 64 * w + i] = f((x >> i) & 1); } } for w in 0..16 { for i in 0..4 { t[584 + 4 * w + i] = f(lm(ws[r + w], i)); } }
            if r < 80 { let [a_, b_, c_, d_, e_, f_, g_, h_] = s; let (w1, w14) = (ws[r + 1], ws[r + 14]); let sg = [w14.rotate_right(19) ^ w14.rotate_right(61) ^ (w14 >> 6), ws[r + 9], w1.rotate_right(1) ^ w1.rotate_right(8) ^ (w1 >> 7), ws[r]];
                let t1 = [h_, e_.rotate_right(14) ^ e_.rotate_right(18) ^ e_.rotate_right(41), (e_ & f_) ^ (!e_ & g_), k[r], ws[r]]; let t2 = [a_.rotate_right(28) ^ a_.rotate_right(34) ^ a_.rotate_right(39), (a_ & b_) ^ (a_ & c_) ^ (b_ & c_)];
                let mut put = |off: usize, w: usize, xs: &[u64]| { let mut c = 0; for i in 0..4 { let v: u64 = xs.iter().map(|x| lm(*x, i)).sum::<u64>() + c; c = v >> 16; for j in 0..w { t[off + w * i + j] = f((c >> j) & 1); } } };
                put(648, 2, &sg); put(656, 3, &[&t1[..], &[d_]].concat()); put(668, 3, &[&t1[..], &t2[..]].concat());
            } else { let dg = be(&comp(&k, bl)); for j in 0..64 { t[680 + j] = f(dg[j] as u64); } for w in 0..8 { let mut c = 0; for i in 0..4 { let v = lm(s[w], i) + lm(bl.init[w], i) + c; c = v >> 16; t[744 + 4 * w + i] = f(c); } }
                if bi == 2 { p[3] = F::ONE; } else { p[65] = f([500, 1000][bi]); p[66] = F::ONE; } } } }
    (uni, w, T::Sha { pre: RowMajorMatrix::new(pre, SHP) }, RowMajorMatrix::new(tr, SHW))
}
