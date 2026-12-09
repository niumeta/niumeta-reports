// Ristretto255 盲化段：全部非确定提示由调用方作为私有输入给出，本库只写约束。
pub mod consts;
pub mod blake3;
use bignum::{BigNum, ED25519_Fq as Fq};
use bignum::bignum::evaluate_quadratic_expression as eqz;
use consts::{d, d_minus_one_sq, one_minus_d_sq, sqrt_ad_m1, sqrt_m1};

fn one() -> Fq { Fq::one() }
pub type L = [u128; 3];

fn w(x: L) -> Fq {
    let r = Fq::from_limbs(x);
    r.validate_in_range();
    r
}

// a*b = c
fn mulc(a: Fq, b: Fq, c: Fq) {
    eqz([[a]], [[false]], [[b]], [[false]], [c], [true]);
}

pub struct Pt { pub x: Fq, pub y: Fq }
// k = d*x*y, m = x*y
pub struct Cached { pub x: Fq, pub y: Fq, pub k: Fq }

// 仿射加倍 h = [D, x3, y3]；D = y^2 - x^2 = 1 + d x^2 y^2 != 0（曲线上恒成立）
fn dbl(a: Pt, h: [L; 3]) -> Pt {
    let (dd, x3, y3) = (w(h[0]), w(h[1]), w(h[2]));
    eqz([[a.y, a.x]], [[false, true]], [[a.y, a.x]], [[false, false]], [dd], [true]);
    eqz([[x3], [a.x]], [[false], [true]], [[dd, Fq::zero()], [a.y, a.y]], [[false, false], [false, false]], [Fq::zero()], [false]);
    eqz(
        [[y3], [a.x]], [[false], [true]],
        [[one(), one(), dd], [a.x, a.x, Fq::zero()]], [[false, false, true], [false, false, false]],
        [dd], [true],
    );
    Pt { x: x3, y: y3 }
}

// 完备扭曲 Edwards 加法（a = -1）；h = [M, C, x3, y3]
fn add(a: Pt, b: Cached, h: [L; 4]) -> Pt {
    let (m, c, x3, y3) = (w(h[0]), w(h[1]), w(h[2]), w(h[3]));
    mulc(a.x, a.y, m);
    mulc(m, b.k, c);
    eqz([[x3, Fq::zero()], [a.x, Fq::zero()], [a.y, Fq::zero()]], [[false, false], [true, false], [true, false]],
        [[one(), c], [b.y, Fq::zero()], [b.x, Fq::zero()]], [[false, false], [false, false], [false, false]], [Fq::zero()], [false]);
    eqz([[y3], [a.y], [a.x]], [[false], [true], [true]],
        [[one(), c], [b.y, Fq::zero()], [b.x, Fq::zero()]], [[false, true], [false, false], [false, false]], [Fq::zero()], [false]);
    Pt { x: x3, y: y3 }
}

// h = [M, k]
fn cache(a: Pt, h: [L; 2]) -> Cached {
    let (m, k) = (w(h[0]), w(h[1]));
    mulc(a.x, a.y, m);
    mulc(m, d(), k);
    Cached { x: a.x, y: a.y, k }
}

fn on_curve(a: Pt, h: [L; 2]) -> Cached {
    let c = cache(a, h);
    let m = w(h[0]);
    // y^2 - x^2 = 1 + d x^2 y^2 = 1 + k*m
    eqz([[a.y, a.x], [c.k, Fq::zero()]], [[false, true], [true, false]], [[a.y, a.x], [m, Fq::zero()]], [[false, false], [false, false]], [one()], [true]);
    c
}

pub struct TblH { pub c1: [L; 2], pub adds: [[L; 4]; 14], pub caches: [[L; 2]; 14] }

// 0..15 倍表，展平成 9 个肢
fn table(p: Cached, h: TblH) -> [[Field; 9]; 16] {
    let mut t = [[0; 9]; 16];
    t[0][3] = 1;
    let mut cur = Pt { x: p.x, y: p.y };
    let mut cc = p;
    t[1] = flat(p);
    for i in 0..14 {
        cur = add(cur, p, h.adds[i]);
        cc = cache(cur, h.caches[i]);
        t[i + 2] = flat(cc);
    }
    t
}
fn flat(c: Cached) -> [Field; 9] {
    let (x, y, k) = (c.x.get_limbs(), c.y.get_limbs(), c.k.get_limbs());
    [x[0] as Field, x[1] as Field, x[2] as Field, y[0] as Field, y[1] as Field, y[2] as Field, k[0] as Field, k[1] as Field, k[2] as Field]
}
// 表项各肢已在写入处做过范围检查；ROM 读回同一值
fn sel(t: [[Field; 9]; 16], dig: u8) -> Cached {
    let e = t[dig as u32];
    let f = |i: u32| e[i] as u128;
    Cached { x: Fq::from_limbs([f(0), f(1), f(2)]), y: Fq::from_limbs([f(3), f(4), f(5)]), k: Fq::from_limbs([f(6), f(7), f(8)]) }
}

pub global NW: u32 = 32;
pub struct MulH {
    pub tp: TblH,
    pub tq: TblH,
    pub dbls: [[[L; 3]; 4]; 31],
    pub adds: [[[L; 4]; 2]; 32],
}

// 约束 a*P + b*Q' 落在 E[4]，即 ristretto 意义下 a*P = -b*Q'。
pub fn relation(p: Cached, q: Cached, a: [u8; NW], b: [u8; NW], h: MulH) {
    let tp = table(p, h.tp);
    let tq = table(q, h.tq);
    let s = sel(tp, a[0]);
    let mut acc = add(Pt { x: s.x, y: s.y }, sel(tq, b[0]), h.adds[0][1]);
    for i in 1..NW {
        for j in 0..4 { acc = dbl(acc, h.dbls[i - 1][j]); }
        acc = add(acc, sel(tp, a[i]), h.adds[i][0]);
        acc = add(acc, sel(tq, b[i]), h.adds[i][1]);
    }
    // E[4] = {(0,±1),(±i,0)}：x*y = 0
    eqz([[acc.x]], [[false]], [[acc.y]], [[false]], [Fq::zero()], [false]);
}

fn lsb(x: L, hi: u128) -> bool {
    // x[0] = 2*hi + bit
    let bit = x[0] as Field - 2 * (hi as Field);
    (hi as Field).assert_max_bit_size::<119>();
    assert(bit * (bit - 1) == 0);
    bit == 1
}

// 单向映射一半：t 为 255 位整数；返回射影 -> 仿射点
pub struct MapH {
    pub ok: bool, pub s: L, pub s_hi: u128,
    pub r: L, pub rd: L, pub u: L, pub v: L, pub rhs: L, pub ss: L, pub cr: L, pub n: L, pub w1: L, pub w0: L, pub x: L, pub y: L,
}
pub fn elligator(t: Fq, h: MapH) -> Pt {
    let z = Fq::zero();
    let (r, rd, u, v, rhs, ss, cr, n, w1, w0, x, y, s) =
        (w(h.r), w(h.rd), w(h.u), w(h.v), w(h.rhs), w(h.ss), w(h.cr), w(h.n), w(h.w1), w(h.w0), w(h.x), w(h.y), w(h.s));
    // r = i t^2，用 rhs 之外的辅助：i*t 由常数乘
    let it = t * sqrt_m1();
    mulc(it, t, r);
    eqz([[r, one()]], [[false, false]], [[one_minus_d_sq()]], [[false]], [u], [true]);
    mulc(r, d(), rd);
    // v = (-1 - rd)(r + d)
    eqz([[one(), rd]], [[true, true]], [[r, d()]], [[false, false]], [v], [true]);
    // c = ok ? -1 : r ; rhs = ok ? u : r*u ; v s^2 = rhs
    let c2 = bignum::bignum::conditional_select(one(), r, h.ok);
    mulc(c2, u, rhs);
    mulc(s, s, ss);
    mulc(v, ss, rhs);
    // 符号：ok 时 s 偶，否则 -s 偶即 s 奇（s != 0）；s 须规范
    s.validate_in_field();
    assert(lsb(h.s, h.s_hi) == !h.ok);
    // cr = c*(r-1)，N = cr*(d-1)^2 - v
    let cneg = bignum::bignum::conditional_select((-one()), r, h.ok);
    eqz([[cneg, z]], [[false, false]], [[r, one()]], [[false, true]], [cr], [true]);
    eqz([[cr]], [[false]], [[d_minus_one_sq()]], [[false]], [v, n], [true, true]);
    mulc(n, sqrt_ad_m1(), w1);
    eqz([[s, s]], [[false, false]], [[v]], [[false]], [w0], [true]);
    // x = w0/w1, y = (1-s^2)/(1+s^2)
    w1.assert_is_not_equal(z);
    mulc(x, w1, w0);
    // 1 + s^2 = 0 不可达：此时左端 0 而右端 2
    eqz([[y, z]], [[false, false]], [[one(), ss]], [[false, false]], [one(), ss], [true, false]);
    Pt { x, y }
}

pub struct H2GH { pub m1: MapH, pub m2: MapH, pub c: [L; 2], pub add: [L; 4], pub cp: [L; 2] }

pub fn bytes_to_fq255(b: [u8; 32], top: u8) -> Fq {
    // top = b[31] & 0x7f 由调用方给出并在此约束
    let hi = (b[31] as Field - top as Field) / 128;
    assert(hi * (hi - 1) == 0);
    (top as Field).assert_max_bit_size::<7>();
    let mut l = [0 as Field; 3];
    let mut f = 1;
    for i in 0..15 { l[0] += b[i] as Field * f; l[1] += b[15 + i] as Field * f; f *= 256; }
    l[2] = b[30] as Field + 256 * top as Field;
    Fq::from_limbs([l[0] as u128, l[1] as u128, l[2] as u128])
}

pub fn from_uniform(b: [u8; 64], tops: [u8; 2], h: H2GH) -> Cached {
    let mut b1 = [0; 32]; let mut b2 = [0; 32];
    for i in 0..32 { b1[i] = b[i]; b2[i] = b[32 + i]; }
    let p1 = elligator(bytes_to_fq255(b1, tops[0]), h.m1);
    let p2 = elligator(bytes_to_fq255(b2, tops[1]), h.m2);
    let c = cache(p2, h.c);
    cache(add(p1, c, h.add), h.cp)
}

// RFC 9496 解码；u 为 32 字节规范编码，取偶 s
pub struct DecH { pub s_hi: u128, pub ss: L, pub u1s: L, pub u2s: L, pub v: L, pub vu: L, pub i: L, pub ii: L, pub dx: L, pub dxv: L, pub dy: L,
    pub x: L, pub x_hi: u128, pub xneg: bool, pub y: L, pub t: L, pub t_hi: u128, pub k: L, pub du: L }
pub fn decode(b: [u8; 32], h: DecH) -> Cached {
    let z = Fq::zero();
    (b[31] as Field).assert_max_bit_size::<7>();
    let s = bytes_to_fq255(b, b[31]);
    s.validate_in_field();
    assert(!lsb(s.get_limbs(), h.s_hi));
    let (ss, u1s, u2s, v, vu, i, ii, dx, dxv, dy, x, y, t, k, du) = (w(h.ss), w(h.u1s), w(h.u2s), w(h.v), w(h.vu), w(h.i), w(h.ii), w(h.dx), w(h.dxv), w(h.dy), w(h.x), w(h.y), w(h.t), w(h.k), w(h.du));
    mulc(s, s, ss);
    eqz([[one(), ss]], [[false, true]], [[one(), ss]], [[false, true]], [u1s], [true]);
    eqz([[one(), ss]], [[false, false]], [[one(), ss]], [[false, false]], [u2s], [true]);
    mulc(d(), u1s, du);
    eqz([[du, u2s]], [[true, true]], [[one()]], [[false]], [v], [true]);
    mulc(v, u2s, vu);
    mulc(i, i, ii);
    mulc(ii, vu, one());
    eqz([[i, z]], [[false, false]], [[one(), ss]], [[false, false]], [dx], [true]);
    mulc(dx, v, dxv);
    mulc(i, dxv, dy);
    // x = |2 s dx|
    if h.xneg {
        eqz([[s, s]], [[false, false]], [[dx]], [[false]], [x], [false]);
    } else {
        eqz([[s, s]], [[false, false]], [[dx]], [[false]], [x], [true]);
    }
    x.validate_in_field();
    assert(!lsb(h.x, h.x_hi));
    eqz([[one(), ss]], [[false, true]], [[dy]], [[false]], [y], [true]);
    mulc(x, y, t);
    t.validate_in_field();
    assert(!lsb(h.t, h.t_hi));
    y.assert_is_not_equal(z);
    mulc(t, d(), k);
    Cached { x, y, k }
}

// 公开点：坐标由验证者在电路外解码 32 字节得到并作公开输入；电路内仍核在曲线上（廉价）
pub fn public_pt(c: [L; 2], h: [L; 2]) -> Cached { on_curve(Pt { x: w(c[0]), y: w(c[1]) }, h) }

fn cneg(c: Cached, n: bool, h: [L; 2]) -> Cached {
    // h = [x', k']，n 时取负
    let (x, k) = (w(h[0]), w(h[1]));
    let sgn = bignum::bignum::conditional_select((-one()), one(), n);
    mulc(sgn, c.x, x);
    mulc(sgn, c.k, k);
    Cached { x, y: c.y, k }
}

pub struct ScH { pub a: [u8; NW], pub b: [u8; NW], pub neg: bool }
// 证明：存在非零 r = ∓a/b (mod L)，使 B = r P 且 Z = r U。a、b 各 128 位，L 为 253 位素数 ⇒ b != 0 即可逆。
pub fn blind_pair(p: Cached, u: Cached, bb: Cached, zz: Cached, s: ScH, nb: [L; 2], nz: [L; 2], h: [MulH; 2]) {
    let mut sb = 0 as Field;
    let mut sa = 0 as Field;
    for i in 0..NW {
        (s.a[i] as Field).assert_max_bit_size::<4>();
        (s.b[i] as Field).assert_max_bit_size::<4>();
        sa += s.a[i] as Field;
        sb += s.b[i] as Field;
    }
    assert(sb != 0);
    assert(sa != 0);
    relation(p, cneg(bb, s.neg, nb), s.a, s.b, h[0]);
    relation(u, cneg(zz, s.neg, nz), s.a, s.b, h[1]);
}

global DST: [u8; 41] = [72,97,115,104,84,111,71,114,111,117,112,45, 79,80,82,70,86,49,45, 0, 45,114,105,115,116,114,101,116,116,111,50,53,53,45,83,72,65,53,49,50, 40];

pub fn expand_sha512<let N: u32>(inp: [u8; N]) -> [u8; 64] {
    let mut m0 = [0 as u8; 128 + N + 3 + 41];
    for i in 0..N { m0[128 + i] = inp[i]; }
    m0[128 + N + 1] = 64;
    for i in 0..41 { m0[128 + N + 3 + i] = DST[i]; }
    let b0 = sha512::sha512::digest(m0);
    let mut m1 = [0 as u8; 64 + 1 + 41];
    for i in 0..64 { m1[i] = b0[i]; }
    m1[64] = 1;
    for i in 0..41 { m1[65 + i] = DST[i]; }
    sha512::sha512::digest(m1)
}
pub fn finalize_sha512<let N: u32>(inp: [u8; N], u: [u8; 32]) -> [u8; 64] {
    let mut m = [0 as u8; 2 + N + 2 + 32 + 8];
    m[1] = N as u8;
    for i in 0..N { m[2 + i] = inp[i]; }
    m[2 + N + 1] = 32;
    for i in 0..32 { m[4 + N + i] = u[i]; }
    let f = "Finalize".as_bytes();
    for i in 0..8 { m[36 + N + i] = f[i]; }
    sha512::sha512::digest(m)
}
