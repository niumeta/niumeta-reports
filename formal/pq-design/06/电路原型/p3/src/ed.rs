//! Ristretto255 盲化段程序（BS-1 / BS-2 共用）
use crate::prog::*; use num_bigint::{BigInt, BigUint}; use num_integer::Integer; use num_traits::{One, Signed, Zero};
use std::sync::LazyLock;
pub static P: LazyLock<BigUint> = LazyLock::new(|| (BigUint::one() << 255) - 19u32);
pub static L: LazyLock<BigUint> = LazyLock::new(|| (BigUint::one() << 252) + "27742317777372353535851937790883648493".parse::<BigUint>().unwrap());
#[derive(Clone, PartialEq, Debug)] pub struct F(pub BigUint);
impl Fe for F {
    fn int(v: i64) -> F { if v < 0 { F(&*P - BigUint::from(v.unsigned_abs())) } else { F(BigUint::from(v as u64)) } }
    fn add(&self, o: &F) -> F { F((&self.0 + &o.0) % &*P) }
    fn mul(&self, o: &F) -> F { F(&self.0 * &o.0 % &*P) }
    fn neg(&self) -> F { F((&*P - &self.0) % &*P) }
    fn inv(&self) -> F { F(self.0.modpow(&(&*P - 2u32), &P)) }
}
fn odd(a: &F) -> bool { a.0.is_odd() }
fn abs(a: &F) -> F { if odd(a) { a.neg() } else { a.clone() } }
fn i_() -> F { F(BigUint::from(2u32).modpow(&((&*P - 1u32) / 4u32), &P)) }
fn d_() -> F { F::int(-121665).mul(&F::int(121666).inv()) }
pub fn sqrt_ratio(u: &F, v: &F) -> (bool, F) {
    let v3 = v.mul(v).mul(v); let v7 = v3.mul(&v3).mul(v);
    let mut r = u.mul(&v3).mul(&F(u.mul(&v7).0.modpow(&((&*P - 5u32) / 8u32), &P)));
    let c = v.mul(&r).mul(&r); let ok = c == *u; let fl = c == u.neg(); let fi = c == u.neg().mul(&i_());
    if fl || fi { r = r.mul(&i_()); } (ok || fl, abs(&r))
}
pub fn le(b: &[u8]) -> F { F(BigUint::from_bytes_le(b)) }
pub fn decode_native(b: &[u8; 32]) -> (F, F) {
    let s = le(b); let o = F::int(1); let ss = s.mul(&s); let u1 = o.sub(&ss); let u2 = o.add(&ss); let u2s = u2.mul(&u2);
    let v = d_().mul(&u1).mul(&u1).neg().sub(&u2s); let (_, i) = sqrt_ratio(&o, &v.mul(&u2s));
    let dx = i.mul(&u2); let dy = i.mul(&dx).mul(&v); (abs(&F::int(2).mul(&s).mul(&dx)), u1.mul(&dy))
}
#[derive(Clone, Copy)] pub struct Pt { pub x: Op, pub y: Op }
#[derive(Clone, Copy)] pub struct Ca { pub x: Op, pub y: Op, pub k: Op }
/// 需要在整数层面核对的单元：规范性 + 奇偶；与哈希字节的连线
pub enum Aux { Canon { cell: usize, par_a: i64, par_b: i64, ok: Option<usize> }, Link { cell: usize, base: usize, sign: i64, hi: bool, hi_allowed: bool } }
pub struct Out { pub p: Prog<F>, pub aux: Vec<Aux>, pub seg: Vec<(&'static str, usize)> }
pub const BUS_UNI: usize = 1000; pub const BUS_U: usize = 2000;
const D: Op = Op::C(4); const I: Op = Op::C(5); const OMD2: Op = Op::C(6); const DM12: Op = Op::C(7); const SAD: Op = Op::C(8); const ZERO: usize = 9; const ONE: usize = 10;
fn cache(p: &mut Prog<F>, a: Pt) -> Ca { cache_at(p, a, None) }
fn cache_at(p: &mut Prog<F>, a: Pt, at: Option<usize>) -> Ca { let m = p.mul(a.x, a.y); let kv = p.v(m).mul(&p.v(D)); let k = p.place(at, kv); p.rel(&[(1, m, D)], &[(-1, k)], 0); Ca { x: a.x, y: a.y, k } }
fn add(p: &mut Prog<F>, a: Pt, b: Ca) -> Pt { add_at(p, a, b, None) }
fn add_at(p: &mut Prog<F>, a: Pt, b: Ca, at: Option<usize>) -> Pt {
    let m = p.mul(a.x, a.y); let c = p.mul(m, b.k); let (x1, y1, x2, y2, cv) = (p.v(a.x), p.v(a.y), p.v(b.x), p.v(b.y), p.v(c)); let o = F::int(1);
    let x3 = p.place(at, x1.mul(&y2).add(&y1.mul(&x2)).mul(&o.add(&cv).inv()));
    p.rel(&[(1, x3, c), (-1, a.x, b.y), (-1, a.y, b.x)], &[(1, x3)], 0);
    let y3 = p.place(at.map(|a| a + 1), y1.mul(&y2).add(&x1.mul(&x2)).mul(&o.sub(&cv).inv()));
    p.rel(&[(-1, y3, c), (-1, a.y, b.y), (-1, a.x, b.x)], &[(1, y3)], 0);
    Pt { x: x3, y: y3 }
}
fn dbl(p: &mut Prog<F>, a: Pt) -> Pt {
    let dd = p.def(&[(1, a.y, a.y), (-1, a.x, a.x)], &[], 0); let (x, y, dv) = (p.v(a.x), p.v(a.y), p.v(dd));
    let x3 = Op::C(p.cell(F::int(2).mul(&x).mul(&y).mul(&dv.inv()))); p.rel(&[(1, x3, dd), (-2, a.x, a.y)], &[], 0);
    let y3 = Op::C(p.cell(x.mul(&x).add(&y.mul(&y)).mul(&F::int(2).sub(&dv).inv()))); p.rel(&[(-1, y3, dd), (-2, a.x, a.x)], &[(2, y3), (-1, dd)], 0);
    Pt { x: x3, y: y3 }
}
fn nmul(k: &BigUint, q: &(F, F)) -> (F, F) { let o = F::int(1); let ad = |a: &(F, F), b: &(F, F)| { let c = d_().mul(&a.0).mul(&b.0).mul(&a.1).mul(&b.1); (a.0.mul(&b.1).add(&a.1.mul(&b.0)).mul(&o.add(&c).inv()), a.1.mul(&b.1).add(&a.0.mul(&b.0)).mul(&o.sub(&c).inv())) };
    let mut r = (F::int(0), F::int(1)); for i in (0..k.bits()).rev() { r = ad(&r, &r); if k.bit(i) { r = ad(&r, q); } } r }
/// flip：反例用，取错误符号的根（其余自洽）
fn map(p: &mut Prog<F>, aux: &mut Vec<Aux>, t: Op, flip: bool) -> Pt {
    let it = p.mul(I, t); let r = p.mul(it, t); let u = p.def(&[(1, r, OMD2)], &[(1, OMD2)], 0); let rd = p.mul(r, D);
    let v = p.def(&[(-1, rd, r), (-1, rd, D)], &[(-1, r), (-1, D)], 0);
    let (ok, mut sv) = sqrt_ratio(&p.v(u), &p.v(v)); if !ok { sv = abs(&sv.mul(&p.v(t))).neg(); } if flip { sv = sv.neg(); }
    let okc = p.cell(F::int(ok as i64)); let oko = Op::C(okc); let s = p.cell(sv); let so = Op::C(s);
    let c = p.def(&[(-1, oko, r)], &[(1, r), (-1, oko)], 0); // ok ? -1 : r
    let ss = p.mul(so, so); p.rel(&[(1, v, ss), (-1, c, u), (-2, oko, u)], &[], 0); // v s² = ok ? u : r·u
    aux.push(Aux::Canon { cell: s, par_a: 1, par_b: -1, ok: Some(okc) });
    let cr = p.def(&[(1, c, r)], &[(-1, c)], 0); let n = p.def(&[(1, cr, DM12)], &[(-1, v)], 0); let w1 = p.mul(n, SAD); let w0 = p.def(&[(2, so, v)], &[], 0);
    p.nonzero(w1);
    let x = Op::C(p.cell(p.v(w0).mul(&p.v(w1).inv()))); p.rel(&[(1, x, w1)], &[(-1, w0)], 0);
    let sv = p.v(ss); let y = Op::C(p.cell(F::int(1).sub(&sv).mul(&F::int(1).add(&sv).inv()))); p.rel(&[(1, y, ss)], &[(1, y), (1, ss)], -1);
    Pt { x, y }
}
fn decode(p: &mut Prog<F>, aux: &mut Vec<Aux>, b: &[u8; 32]) -> Ca {
    let s = p.cell(le(b)); let so = Op::C(s);
    aux.push(Aux::Link { cell: s, base: BUS_U, sign: 1, hi: false, hi_allowed: false }); aux.push(Aux::Canon { cell: s, par_a: 0, par_b: 0, ok: None });
    let ss = p.mul(so, so); let u1s = p.def(&[(1, ss, ss)], &[(-2, ss)], 1); let u2s = p.def(&[(1, ss, ss)], &[(2, ss)], 1);
    let v = p.def(&[(-1, D, u1s)], &[(-1, u2s)], 0); let vu = p.mul(v, u2s); let (_, iv) = sqrt_ratio(&F::int(1), &p.v(vu));
    let i = Op::C(p.cell(iv)); let ii = p.mul(i, i); p.rel(&[(1, ii, vu)], &[], -1);
    let dx = p.def(&[(1, i, ss)], &[(1, i)], 0); let dxv = p.mul(dx, v); let dy = p.mul(i, dxv); let z = p.def(&[(2, so, dx)], &[], 0);
    let ng = odd(&p.v(z)); let nc = Op::C(p.cell(F::int(ng as i64))); p.rel(&[(1, nc, nc)], &[(-1, nc)], 0);
    let x = p.def(&[(-2, nc, z)], &[(1, z)], 0); let y = p.def(&[(-1, ss, dy)], &[(1, dy)], 0); let t = p.mul(x, y); p.nonzero(y); let k = p.mul(t, D);
    for o in [x, t] { aux.push(Aux::Canon { cell: p.addr(o), par_a: 0, par_b: 0, ok: None }); }
    Ca { x, y, k }
}
fn table(p: &mut Prog<F>, q: Ca) -> usize {
    let base = p.cells.len(); for _ in 0..48 { p.cell(F::int(0)); }
    for (i, o) in [Op::C(ZERO), Op::C(ONE), Op::C(ZERO), q.x, q.y, q.k].into_iter().enumerate() { let v = p.v(o); let c = p.place(Some(base + i), v); p.rel(&[], &[(1, o), (-1, c)], 0); }
    let mut cur = Pt { x: q.x, y: q.y };
    for i in 2..16 { cur = add_at(p, cur, q, Some(base + 3 * i)); cache_at(p, cur, Some(base + 3 * i + 2)); }
    base
}
pub fn short(r: &BigUint) -> (BigUint, BigUint, bool) {
    let l = BigInt::from(L.clone()); let (mut r0, mut r1, mut t0, mut t1) = (l.clone(), BigInt::from(r % &*L), BigInt::zero(), BigInt::one()); let lim = BigInt::one() << 127;
    while r1 >= lim { let q = &r0 / &r1; let n = &r0 - &q * &r1; r0 = r1; r1 = n; let n = &t0 - &q * &t1; t0 = t1; t1 = n; }
    let neg = t1.is_negative(); (r1.to_biguint().unwrap(), t1.abs().to_biguint().unwrap(), !neg)
}
fn nib(a: &BigUint, n: usize) -> Vec<u8> { (0..n).map(|i| ((a >> (4 * (n - 1 - i))) & BigUint::from(15u32)).to_bytes_le()[0]).collect() }
fn straus(p: &mut Prog<F>, a: Ca, b: Ca, da: usize, db: usize, n: usize) {
    let ta = table(p, a); let tb = table(p, b);
    let e = |b: usize, d: usize| Ca { x: Op::D { base: b, dig: d }, y: Op::D { base: b + 1, dig: d }, k: Op::D { base: b + 2, dig: d } };
    let id = Pt { x: Op::C(ZERO), y: Op::C(ONE) }; let mut acc = add(p, id, e(ta, da)); acc = add(p, acc, e(tb, db));
    for i in 1..n { for _ in 0..4 { acc = dbl(p, acc); } acc = add(p, acc, e(ta, da + i)); acc = add(p, acc, e(tb, db + i)); }
    p.rel(&[(1, acc.x, acc.y)], &[], 0);
}
pub fn build(uni: &[u8; 64], r: &BigUint, b: &[u8; 32], z: &[u8; 32], u: &[u8; 32], strict: bool, forge: bool, flip: bool) -> Out {
    let (bp, zp) = (decode_native(b), decode_native(z)); let d = d_(); let o = F::int(1); let dm1 = d.sub(&o);
    let (_, mut sad) = sqrt_ratio(&d.neg().sub(&o), &o); let rfc = F("25063068953384623474111414158702152701244531502492656460079210482610430750235".parse().unwrap()); if sad != rfc { sad = sad.neg(); } assert!(sad == rfc);
    let mut p = Prog::new(vec![bp.0, bp.1, zp.0, zp.1], vec![d.clone(), i_(), o.sub(&d.mul(&d)), dm1.mul(&dm1), sad, F::int(0), F::int(1)]); p.strict = strict;
    let mut aux = vec![]; let mut seg = vec![]; let mut ps = vec![];
    for k in 0..2 { let mut t = [0u8; 32]; t.copy_from_slice(&uni[32 * k..32 * k + 32]); let hi = t[31] >> 7 == 1; t[31] &= 127; let c = p.cell(le(&t));
        aux.push(Aux::Link { cell: c, base: BUS_UNI + 32 * k, sign: -1, hi, hi_allowed: true }); ps.push(map(&mut p, &mut aux, Op::C(c), flip && k == 0)); }
    let c2 = cache(&mut p, ps[1]); let pp = add(&mut p, ps[0], c2); if forge { let f = nmul(r, &(p.v(pp.x), p.v(pp.y))); p.cells[0] = f.0; p.cells[1] = f.1; } // 反例：公开 B 随错误的 P 一并重算，使标量段自洽
    let pc = cache(&mut p, pp); seg.push(("map", p.rows.len()));
    let uc = decode(&mut p, &mut aux, u); seg.push(("decode", p.rows.len()));
    let (a, bb, ng) = short(r); let da = p.digits(&nib(&a, 32), false); let db = p.digits(&nib(&bb, 32), true);
    let nc = Op::C(p.cell(F::int(ng as i64))); p.rel(&[(1, nc, nc)], &[(-1, nc)], 0);
    for (j, q) in [(0usize, pc), (2, uc)] { let y = Op::C(j + 1); let x = p.def(&[(-2, nc, Op::C(j))], &[(1, Op::C(j))], 0); let qn = cache(&mut p, Pt { x, y }); straus(&mut p, q, qn, da, db, 32); }
    seg.push(("two scalar mults", p.rows.len())); Out { p, aux, seg }
}
