//! ecGFp5（y² = x(x² + 2x + 263z)，GF(p⁵)，z⁵ = 3）上的两次标量乘程序；只含群运算段
use crate::prog::*; use num_bigint::{BigInt, BigUint}; use num_traits::{One, Signed, Zero};
pub const GP: u128 = 0xffff_ffff_0000_0001;
#[derive(Clone, PartialEq, Debug)] pub struct Q5(pub [u64; 5]);
impl Fe for Q5 {
    fn int(v: i64) -> Q5 { Q5([(v as i128).rem_euclid(GP as i128) as u64, 0, 0, 0, 0]) }
    fn add(&self, o: &Q5) -> Q5 { Q5(std::array::from_fn(|i| ((self.0[i] as u128 + o.0[i] as u128) % GP) as u64)) }
    fn neg(&self) -> Q5 { Q5(std::array::from_fn(|i| ((GP - self.0[i] as u128) % GP) as u64)) }
    fn mul(&self, o: &Q5) -> Q5 { let mut t = [0u128; 9]; for i in 0..5 { for j in 0..5 { t[i + j] = (t[i + j] + self.0[i] as u128 * o.0[j] as u128 % GP) % GP; } } Q5(std::array::from_fn(|i| ((t[i] + if i < 4 { 3 * t[i + 5] } else { 0 }) % GP) as u64)) }
    fn inv(&self) -> Q5 { self.pow(&(q() - 2u32)) }
}
fn q() -> BigUint { BigUint::from(GP).pow(5) }
impl Q5 {
    pub fn pow(&self, e: &BigUint) -> Q5 { let mut r = Q5::int(1); for i in (0..e.bits()).rev() { r = r.mul(&r); if e.bit(i) { r = r.mul(self); } } r }
    fn sqrt(&self) -> Option<Q5> {
        let h = (q() - 1u32) / 2u32; if self.pow(&h) != Q5::int(1) { return None; }
        let mut s = 0; let mut o = q() - 1u32; while !o.bit(0) { o >>= 1; s += 1; }
        let mut n = Q5([0, 1, 0, 0, 0]); while n.pow(&h) == Q5::int(1) { n.0[0] += 1; }
        let (mut m, mut c, mut t, mut r) = (s, n.pow(&o), self.pow(&o), self.pow(&((&o + 1u32) >> 1)));
        while t != Q5::int(1) { let mut i = 0; let mut tt = t.clone(); while tt != Q5::int(1) { tt = tt.mul(&tt); i += 1; } let mut b = c.clone(); for _ in 0..m - i - 1 { b = b.mul(&b); } m = i; c = b.mul(&b); t = t.mul(&c); r = r.mul(&b); }
        Some(r)
    }
}
type A = Option<(Q5, Q5)>;
fn bb() -> Q5 { Q5([0, 263, 0, 0, 0]) }
fn nadd(a: &A, b: &A) -> A {
    let (Some(p), Some(r)) = (a, b) else { return if a.is_none() { b.clone() } else { a.clone() } };
    let l = if p.0 == r.0 { if p.1 != r.1 || p.1.is0() { return None; } let x = &p.0; Q5::int(3).mul(x).mul(x).add(&Q5::int(4).mul(x)).add(&bb()).mul(&Q5::int(2).mul(&p.1).inv()) } else { r.1.sub(&p.1).mul(&r.0.sub(&p.0).inv()) };
    let x = l.mul(&l).sub(&Q5::int(2)).sub(&p.0).sub(&r.0); let y = l.mul(&p.0.sub(&x)).sub(&p.1); Some((x, y))
}
fn nmul(k: &BigUint, p: &A) -> A { let mut r = None; for i in (0..k.bits()).rev() { r = nadd(&r, &r); if k.bit(i) { r = nadd(&r, p); } } r }
pub fn order() -> BigUint { "1067993516717146951041484916571792702745057740581727230159139685185762082554198619328292418486241".parse().unwrap() }
#[derive(Clone, Copy)] struct Pt { x: Op, y: Op }
fn step(p: &mut Prog<Q5>, l: Op, a: Pt, x2: Op, at: Option<usize>) -> Pt {
    let lv = p.v(l); let xv = lv.mul(&lv).sub(&Q5::int(2)).sub(&p.v(a.x)).sub(&p.v(x2)); let x3 = p.place(at, xv);
    if a.x == x2 { p.rel(&[(1, l, l)], &[(-2, a.x), (-1, x3)], -2) } else { p.rel(&[(1, l, l)], &[(-1, a.x), (-1, x2), (-1, x3)], -2) };
    let yv = lv.mul(&p.v(a.x).sub(&p.v(x3))).sub(&p.v(a.y)); let y3 = p.place(at.map(|a| a + 1), yv); p.rel(&[(1, l, a.x), (-1, l, x3)], &[(-1, a.y), (-1, y3)], 0); Pt { x: x3, y: y3 }
}
fn add(p: &mut Prog<Q5>, a: Pt, b: Pt, at: Option<usize>) -> Pt {
    let dx = p.v(b.x).sub(&p.v(a.x)); let iv = dx.inv(); let l = Op::C(p.cell(p.v(b.y).sub(&p.v(a.y)).mul(&iv))); let i = Op::C(p.cell(iv));
    p.rel(&[(1, i, b.x), (-1, i, a.x)], &[], -1); p.rel(&[(1, l, b.x), (-1, l, a.x)], &[(-1, b.y), (1, a.y)], 0); step(p, l, a, b.x, at)
}
fn dbl(p: &mut Prog<Q5>, a: Pt, at: Option<usize>) -> Pt {
    let x = p.v(a.x); let l = Op::C(p.cell(Q5::int(3).mul(&x).mul(&x).add(&Q5::int(4).mul(&x)).add(&bb()).mul(&Q5::int(2).mul(&p.v(a.y)).inv())));
    p.rel(&[(2, l, a.y), (-3, a.x, a.x)], &[(-4, a.x), (-1, Op::C(4))], 0); step(p, l, a, a.x, at)
}
const W: usize = 41;
pub fn build(strict: bool) -> (Prog<Q5>, Vec<(&'static str, usize)>) {
    let n = order(); let mut x = Q5([5, 1, 2, 3, 4]);
    let g: A = loop { let r = x.mul(&x.mul(&x).add(&Q5::int(2).mul(&x)).add(&bb())); if let Some(y) = r.sqrt() { break nadd(&Some((x.clone(), y.clone())), &Some((x, y))); } x.0[0] += 1; };
    assert!(nmul(&n, &g).is_none(), "order"); let v = nmul(&BigUint::from(987654321u64), &g); let u = nadd(&v, &v);
    let s: BigUint = (0..W).map(|i| BigUint::one() << (4 * i)).sum(); let mut r = BigUint::from(0x1234_5678_9abc_def1u64).pow(5) % &n;
    // a ≡ -σ r b；两个半长标量各重编码到数字 1..16（41 位十六进制，留 4 位余量：加 n 的倍数不需要，直接换 r 重试）
    let (a, b, ng) = loop { let (mut r0, mut r1, mut t0, mut t1) = (BigInt::from(n.clone()), BigInt::from(r.clone()), BigInt::zero(), BigInt::one()); let lim = BigInt::one() << 162;
        while r1 >= lim { let q = &r0 / &r1; let m = &r0 - &q * &r1; r0 = r1; r1 = m; let m = &t0 - &q * &t1; t0 = t1; t1 = m; }
        // 放大同一因子使两者都 ≥ S
        let neg = t1.is_negative(); let (mut a, mut b) = (r1.to_biguint().unwrap(), t1.abs().to_biguint().unwrap()); let top = BigUint::one() << (4 * W);
        for f in 2u32.. { if (&a >= &s && &b >= &s) || a >= top || b >= top { break; } let (a0, b0) = (r1.to_biguint().unwrap(), t1.abs().to_biguint().unwrap()); a = a0 * f; b = b0 * f; }
        if a >= s && b >= s && a < top && b < top { break (a, b, !neg); } r = (r * 3u32 + 1u32) % &n; };
    let bp = nmul(&r, &g); let zp = nmul(&r, &u); let (bp, zp, g, v) = (bp.unwrap(), zp.unwrap(), g.unwrap(), v.unwrap());
    let mut p = Prog::new(vec![bp.0, bp.1, zp.0, zp.1], vec![bb()]); p.strict = strict; let mut seg = vec![];
    let nib = |a: BigUint| -> Vec<u8> { (0..W).map(|i| ((&a >> (4 * (W - 1 - i))) & BigUint::from(15u32)).to_bytes_le()[0]).collect() };
    let da = p.digits(&nib(a - &s), false); let db = p.digits(&nib(b - &s), true);
    let nc = Op::C(p.cell(Q5::int(ng as i64))); p.rel(&[(1, nc, nc)], &[(-1, nc)], 0);
    let pp = Pt { x: Op::C(p.cell(g.0)), y: Op::C(p.cell(g.1)) }; let vv = Pt { x: Op::C(p.cell(v.0)), y: Op::C(p.cell(v.1)) };
    for q in [pp, vv] { let xx = p.mul(q.x, q.x); p.rel(&[(1, q.y, q.y), (-1, xx, q.x), (-1, q.x, Op::C(4))], &[(-2, xx)], 0); }
    let uu = dbl(&mut p, vv, None); seg.push(("setup", p.rows.len()));
    for (j, q) in [(0usize, pp), (2, uu)] {
        let y = p.def(&[(-2, nc, Op::C(j + 1))], &[(1, Op::C(j + 1))], 0); let qn = Pt { x: Op::C(j), y }; let mut tb = vec![];
        for q in [q, qn] { let base = p.cells.len(); for _ in 0..48 { p.cell(Q5::int(0)); } for (i, o) in [q.x, q.y].into_iter().enumerate() { let v = p.v(o); let c = p.place(Some(base + i), v); p.rel(&[], &[(1, o), (-1, c)], 0); }
            let mut cur = dbl(&mut p, q, Some(base + 3)); for i in 2..16 { cur = add(&mut p, cur, q, Some(base + 3 * i)); } tb.push(base); }
        let e = |t: usize, d: usize| Pt { x: Op::D { base: t, dig: d }, y: Op::D { base: t + 1, dig: d } };
        let mut acc = { let (a, b) = (e(tb[0], da), e(tb[1], db)); let b = b_static(&mut p, b); add(&mut p, a, b, None) };
        for i in 1..W { for _ in 0..4 { acc = dbl(&mut p, acc, None); } acc = add(&mut p, acc, e(tb[0], da + i), None);
            let t = e(tb[1], db + i); if i + 1 < W { acc = add(&mut p, acc, t, None); } else { p.rel(&[], &[(1, acc.x), (-1, t.x)], 0); p.rel(&[], &[(1, acc.y), (1, t.y)], 0); } }
    }
    seg.push(("two scalar mults", p.rows.len())); (p, seg)
}
// 一行只能带一个数字：把首个表项搬到普通单元
fn b_static(p: &mut Prog<Q5>, b: Pt) -> Pt { let vx = p.v(b.x); let vy = p.v(b.y); let x = Op::C(p.cell(vx)); let y = Op::C(p.cell(vy)); p.rel(&[], &[(1, b.x), (-1, x)], 0); p.rel(&[], &[(1, b.y), (-1, y)], 0); Pt { x, y } }
