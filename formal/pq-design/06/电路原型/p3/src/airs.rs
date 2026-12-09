//! 各表的约束。LB = 每单元肢数：32（字节肢，KoalaBear，非原生 2^255-19）或 5（Goldilocks，原生 GF(p^5)）。
use crate::ed::Aux; use crate::prog::*; use p3_air::{Air, AirBuilder, BaseAir, WindowAccess}; use p3_field::{Field, PrimeCharacteristicRing, PrimeField64};
use p3_lookup::{Count, InteractionBuilder}; use p3_matrix::dense::RowMajorMatrix;
pub const QL: usize = 33; pub const WL: usize = 63;
/// p = 2^255-19 的字节
pub fn pl(i: usize) -> i64 { match i { 0 => 237, 31 => 127, _ => 255 } }
#[derive(Clone)]
pub enum T<F> { Vm { pre: RowMajorMatrix<F>, lb: usize }, Cell { pre: RowMajorMatrix<F>, lb: usize }, Fix { pre: RowMajorMatrix<F>, lb: usize, npub: usize }, Byte, Aux { pre: RowMajorMatrix<F> }, Sha { pre: RowMajorMatrix<F> } }
// Vm 预处理：7 地址, 7 启用, 7 动态标志, 3 乘积系数, 7 线性系数, 常数, 数字下标, 数字启用
pub const VP: usize = 34;
pub const AUXP: usize = 12; pub const AUXW: usize = 32 * 3 + 3;
pub const SHP: usize = 5 + 4 + 32 + 24 + 2; pub const SHW: usize = 6 * 64 + 8 + 3 * 64 + 64 + 8 + 24 + 64 + 32;
impl<F: Field> BaseAir<F> for T<F> {
    fn width(&self) -> usize { match self { T::Vm { lb, .. } => 7 * lb + 1 + if *lb == 32 { QL + 2 * WL } else { 0 }, T::Cell { lb, .. } => lb + 5 + if *lb == 32 { 0 } else { 4 }, T::Fix { lb, .. } => lb + 1, T::Byte => 1, T::Aux { .. } => AUXW, T::Sha { .. } => SHW } }
    fn preprocessed_trace(&self) -> Option<RowMajorMatrix<F>> { match self { T::Vm { pre, .. } | T::Cell { pre, .. } | T::Fix { pre, .. } | T::Aux { pre } | T::Sha { pre } => Some(pre.clone()), T::Byte => Some(RowMajorMatrix::new((0..256).map(F::from_u32).collect(), 1)) } }
    fn preprocessed_width(&self) -> usize { match self { T::Vm { pre, .. } | T::Cell { pre, .. } | T::Fix { pre, .. } | T::Aux { pre } | T::Sha { pre } => pre.width, T::Byte => 1 } }
    fn num_public_values(&self) -> usize { match self { T::Fix { lb, npub, .. } => lb * npub, T::Sha { .. } => 64, _ => 0 } }
    fn preprocessed_next_row_columns(&self) -> Vec<usize> { vec![] }
    fn main_next_row_columns(&self) -> Vec<usize> { match self { T::Cell { lb, .. } => vec![lb + 3], T::Sha { .. } => (0..SHW).collect(), _ => vec![] } }
}
impl<AB: InteractionBuilder> Air<AB> for T<AB::F> where AB::F: Field {
    fn eval(&self, b: &mut AB) {
        let m: Vec<AB::Expr> = b.main().current_slice().iter().map(|x| (*x).into()).collect();
        let p: Vec<AB::Expr> = b.preprocessed().current_slice().iter().map(|x| (*x).into()).collect();
        let one = AB::Expr::ONE; let n = |v: i64| AB::Expr::from_i64(v);
        match self {
            T::Byte => b.push_interaction("byte", [p[0].clone()], Count::provided(-m[0].clone())),
            T::Vm { lb, .. } => { let lb = *lb; let dg = m[7 * lb].clone(); let l = |s: usize, i: usize| m[s * lb + i].clone();
                for s in 0..7 { let mut f = vec![p[s].clone() + n(3) * p[14 + s].clone() * dg.clone()]; f.extend((0..lb).map(|i| l(s, i))); b.push_interaction("cell", f, Count::bounded(p[7 + s].clone(), 1)); }
                b.push_interaction("digit", [p[32].clone(), dg], Count::bounded(p[33].clone(), 1));
                let mut v = vec![AB::Expr::ZERO; 64.max(2 * lb)];
                for k in 0..3 { for d in 0..2 * lb - 1 { let mut t = AB::Expr::ZERO; for i in d.saturating_sub(lb - 1)..=d.min(lb - 1) { t += l(2 * k, i) * l(2 * k + 1, d - i); } v[d] += p[21 + k].clone() * t; } }
                for s in 0..7 { for i in 0..lb { v[i] += p[24 + s].clone() * l(s, i); } } v[0] += p[31].clone();
                if lb == 5 { for i in 0..5 { let t = v[i].clone() + if i < 4 { n(3) * v[i + 5].clone() } else { AB::Expr::ZERO }; b.assert_zero(t); } return; }
                let q = &m[7 * lb + 1..7 * lb + 1 + QL]; let w = &m[7 * lb + 1 + QL..];
                // v(x) - (q(x) - 8x^32) p(x) = (x - 256) w(x)，w 系数带 2^15 偏移
                for i in 0..QL { for j in 0..32 { if i + j < 64 { v[i + j] -= q[i].clone() * n(pl(j)); } } } for j in 0..32 { if 32 + j < 64 { v[32 + j] += n(8 * pl(j)); } }
                let wi = |i: usize| w[2 * i].clone() + n(256) * w[2 * i + 1].clone() - n(1 << 15);
                for i in 0..64 { let mut t = v[i].clone(); if i < WL { t += n(256) * wi(i); } if i > 0 { t -= wi(i - 1); } b.assert_zero(t); }
                for x in q.iter().chain(w) { b.push_interaction("byte", [x.clone()], 1); }
            }
            T::Cell { lb, .. } => { let lb = *lb; let mut f = vec![p[0].clone()]; f.extend(m[..lb].iter().cloned()); b.push_interaction("cell", f, Count::provided(-(m[lb].clone() * p[1].clone())));
                // 数字：p[2] 下标, p[3] 启用, p[4] 属于 b；m[lb+1] 数字, +2 次数, +3 累加, +4 逆元
                let dg = m[lb + 1].clone(); b.push_interaction("digit", [p[2].clone(), dg.clone()], Count::provided(-(m[lb + 2].clone() * p[3].clone())));
                if lb == 32 { for x in &m[..32] { b.push_interaction("byte", [x.clone()], 1); } b.push_interaction("byte", [dg.clone()], 1); b.push_interaction("byte", [dg.clone() * n(16)], 1); }
                else { let mut t = AB::Expr::ZERO; for i in 0..4 { let x = m[lb + 5 + i].clone(); b.assert_bool(x.clone()); t += x * n(1 << i); } b.assert_zero(t - dg.clone()); }
                let s = m[lb + 3].clone(); let sn: AB::Expr = b.main().next_slice()[lb + 3].into(); b.when_first_row().assert_zero(s.clone()); b.when_transition().assert_zero(sn - s.clone() - p[4].clone() * dg);
                b.when_last_row().assert_one(s * m[lb + 4].clone());
            }
            T::Fix { lb, npub, .. } => { let lb = *lb; let mut f = vec![p[0].clone()]; f.extend(m[..lb].iter().cloned()); b.push_interaction("cell", f, Count::provided(-(m[lb].clone() * p[1].clone())));
                let pv: Vec<AB::Expr> = b.public_values().iter().map(|x| (*x).into()).collect();
                for i in 0..lb { b.assert_zero(p[2].clone() * (m[i].clone() - p[3 + npub + i].clone())); for k in 0..*npub { b.assert_zero(p[3 + k].clone() * (m[i].clone() - pv[k * lb + i].clone())); } }
            }
            T::Aux { .. } => { // p: addr,en,canon,par_a,par_b,ok_addr,ok_en,link_base,link_mult(±1),备用,hi_allowed,顶字节<128
                let v = &m[..32]; let c = &m[32..64]; let cy = &m[64..96]; let (h, hi, ok) = (m[96].clone(), m[97].clone(), m[98].clone()); let cn = p[2].clone();
                let mut f = vec![p[0].clone()]; f.extend(v.iter().cloned()); b.push_interaction("cell", f, Count::bounded(p[1].clone(), 1));
                let mut f = vec![p[5].clone(), ok.clone()]; f.extend((0..31).map(|_| AB::Expr::ZERO)); b.push_interaction("cell", f, Count::bounded(p[6].clone(), 1)); b.assert_bool(ok.clone()); b.assert_bool(hi.clone()); b.assert_zero(hi.clone() * (one.clone() - p[10].clone()));
                for i in 0..32 { b.assert_bool(cy[i].clone()); let pm1 = if i == 0 { 236 } else { pl(i) }; let ci = if i > 0 { cy[i - 1].clone() } else { AB::Expr::ZERO };
                    b.assert_zero(cn.clone() * (v[i].clone() + c[i].clone() + ci - n(pm1) - n(256) * cy[i].clone())); b.push_interaction("byte", [c[i].clone()], 1); }
                b.assert_zero(cn.clone() * cy[31].clone()); b.assert_zero(cn * (v[0].clone() - n(2) * h.clone() - p[3].clone() - p[4].clone() * ok)); b.push_interaction("byte", [h.clone()], 1); b.push_interaction("byte", [h * n(2)], 1); b.push_interaction("byte", [p[11].clone() * v[31].clone() * n(2)], 1);
                for j in 0..32 { let x = if j == 31 { v[31].clone() + n(128) * hi.clone() } else { v[j].clone() }; b.push_interaction("hb", [p[7].clone() + n(j as i64), x], Count::bounded(p[8].clone(), 1)); }
            }
            T::Sha { .. } => sha(b, &m, &p),
        }
    }
}
// Sha 预处理：start,round,out,pubout,（备用）| K 4 | init 32 | 8×(const_en|const/addr|mult) | digest base, digest mult
fn sha<AB: InteractionBuilder>(b: &mut AB, m: &[AB::Expr], p: &[AB::Expr]) {
    let nx: Vec<AB::Expr> = b.main().next_slice().iter().map(|x| (*x).into()).collect(); let n = |v: i64| AB::Expr::from_i64(v);
    let (start, round, out, pubo) = (p[0].clone(), p[1].clone(), p[2].clone(), p[3].clone()); let k = &p[5..9]; let init = &p[9..41]; let mb = &p[41..65];
    // 列：a b c e f g 各 64 位 | d h 各 4 肢 | B0 B1 B14 各 64 位 | 窗口 16×4 肢 | 调度进位 4×2 位 | e 进位 4×3 | a 进位 4×3 | 摘要 64 字节 | 摘要进位 32
    let bit = |r: &[AB::Expr], w: usize| r[64 * w..64 * w + 64].to_vec(); let limb = |x: &[AB::Expr], i: usize| { let mut t = AB::Expr::ZERO; for j in 0..16 { t += x[16 * i + j].clone() * n(1 << j); } t };
    for x in &m[0..384] { b.assert_bool(x.clone()); } for x in &m[392..584] { b.assert_bool(x.clone()); } for x in &m[648..680] { b.assert_bool(x.clone()); } for x in &m[744..776] { b.assert_bool(x.clone()); }
    let (a, bb, c, e, f, g) = (bit(m, 0), bit(m, 1), bit(m, 2), bit(m, 3), bit(m, 4), bit(m, 5)); let d = &m[384..388]; let h = &m[388..392]; let (b0, b1, b14) = (m[392..456].to_vec(), m[456..520].to_vec(), m[520..584].to_vec()); let win = &m[584..648];
    let na = bit(&nx, 0); let ne = bit(&nx, 3);
    for i in 0..64 { for (x, y) in [(1, &a), (2, &bb), (4, &e), (5, &f)] { b.assert_zero(round.clone() * (nx[64 * x + i].clone() - y[i].clone())); } }
    let xor3 = |x: &AB::Expr, y: &AB::Expr, z: &AB::Expr| { let t = x.clone() + y.clone() - n(2) * x.clone() * y.clone(); t.clone() + z.clone() - n(2) * t * z.clone() };
    let rot = |x: &[AB::Expr], r: [usize; 3], shr: bool| -> Vec<AB::Expr> { (0..64).map(|i| { let z = if shr && i + r[2] >= 64 { AB::Expr::ZERO } else { x[(i + r[2]) % 64].clone() }; xor3(&x[(i + r[0]) % 64], &x[(i + r[1]) % 64], &z) }).collect() };
    let s1 = rot(&e, [14, 18, 41], false); let s0 = rot(&a, [28, 34, 39], false); let sg0 = rot(&b1, [1, 8, 7], true); let sg1 = rot(&b14, [19, 61, 6], true);
    let ch: Vec<_> = (0..64).map(|i| e[i].clone() * (f[i].clone() - g[i].clone()) + g[i].clone()).collect();
    let mj: Vec<_> = (0..64).map(|i| { let t = a[i].clone() * bb[i].clone(); t.clone() + c[i].clone() * (a[i].clone() + bb[i].clone() - n(2) * t) }).collect();
    let cs = &m[648..656]; let ce = &m[656..668]; let ca = &m[668..680]; let cv = |c: &[AB::Expr], i: usize, w: usize| { let mut t = AB::Expr::ZERO; for j in 0..w { t += c[w * i + j].clone() * n(1 << j); } t };
    for i in 0..4 { let cin = |c: &[AB::Expr], w| if i > 0 { cv(c, i - 1, w) } else { AB::Expr::ZERO };
        b.assert_zero(round.clone() * (nx[384 + i].clone() - limb(&c, i))); b.assert_zero(round.clone() * (nx[388 + i].clone() - limb(&g, i)));
        let t1 = h[i].clone() + limb(&s1, i) + limb(&ch, i) + k[i].clone() + win[i].clone();
        b.assert_zero(round.clone() * (t1.clone() + d[i].clone() + cin(ce, 3) - limb(&ne, i) - n(65536) * cv(ce, i, 3)));
        b.assert_zero(round.clone() * (t1 + limb(&s0, i) + limb(&mj, i) + cin(ca, 3) - limb(&na, i) - n(65536) * cv(ca, i, 3)));
        b.assert_zero(win[i].clone() - limb(&b0, i)); b.assert_zero(win[4 + i].clone() - limb(&b1, i)); b.assert_zero(win[56 + i].clone() - limb(&b14, i));
        for w in 0..15 { b.assert_zero(round.clone() * (nx[584 + 4 * w + i].clone() - win[4 * (w + 1) + i].clone())); }
        b.assert_zero(round.clone() * (limb(&sg1, i) + win[36 + i].clone() + limb(&sg0, i) + win[i].clone() + cin(cs, 2) - nx[584 + 60 + i].clone() - n(65536) * cv(cs, i, 2)));
        // 初态
        for (w, l) in [limb(&a, i), limb(&bb, i), limb(&c, i), d[i].clone(), limb(&e, i), limb(&f, i), limb(&g, i), h[i].clone()].into_iter().enumerate() {
            b.assert_zero(start.clone() * (l.clone() - init[4 * w + i].clone()));
            let by = |j: usize| m[680 + 8 * w + 7 - j].clone(); let c_in = if i > 0 { m[744 + 4 * w + i - 1].clone() } else { AB::Expr::ZERO };
            b.assert_zero(out.clone() * (l + init[4 * w + i].clone() + c_in - by(2 * i) - n(256) * by(2 * i + 1) - n(65536) * m[744 + 4 * w + i].clone()));
        }
    }
    for j in 0..8 { let o = 8 * (7 - j); let mut t = AB::Expr::ZERO; for i in 0..8 { t += b0[o + i].clone() * n(1 << i); } b.assert_zero(mb[3 * j].clone() * (t.clone() - mb[3 * j + 1].clone())); b.push_interaction("hb", [mb[3 * j + 1].clone(), t], Count::bounded(mb[3 * j + 2].clone(), 1)); }
    let pv: Vec<AB::Expr> = b.public_values().iter().map(|x| (*x).into()).collect();
    for j in 0..64 { b.push_interaction("hb", [p[65].clone() + n(j as i64), m[680 + j].clone()], Count::bounded(p[66].clone(), 1)); b.assert_zero(pubo.clone() * (m[680 + j].clone() - pv[j].clone())); }
}
/// 由程序生成 Vm / Cell / Fix 的预处理与主迹。`enc` 把值变为肢。
pub struct Built<F> { pub airs: Vec<T<F>>, pub traces: Vec<RowMajorMatrix<F>>, pub pvs: Vec<Vec<F>>, pub names: Vec<&'static str> }
pub fn tables<F: PrimeField64, V: Fe>(p: &Prog<V>, lb: usize, enc: impl Fn(&V) -> Vec<u64>, extra_reads: &[usize], qw: impl Fn(&Row) -> Vec<u64>, pubs_override: Option<Vec<V>>) -> Built<F> {
    let u = |x: u64| F::from_u64(x); let lim: Vec<Vec<u64>> = p.cells.iter().map(&enc).collect(); let nc = p.cells.len(); let mut mult = vec![0u64; nc]; for &r in extra_reads { mult[r] += 1; } let mut dm = vec![0u64; p.dig.len()];
    let hv = p.rows.len().next_power_of_two().max(256); let vw = 7 * lb + 1 + if lb == 32 { QL + 2 * WL } else { 0 }; let mut pre = F::zero_vec(hv * VP); let mut tr = F::zero_vec(hv * vw);
    for ri in 0..hv { let z = Row::default(); let r = p.rows.get(ri).unwrap_or(&z); let pr = &mut pre[ri * VP..][..VP]; let t = &mut tr[ri * vw..][..vw]; let mut dig = None;
        for s in 0..7 { if let Some(o) = r.ops[s] { let a = p.addr(o); mult[a] += 1; pr[7 + s] = F::ONE; match o { Op::C(a) => pr[s] = u(a as u64), Op::D { base, dig: d } => { pr[s] = u(base as u64); pr[14 + s] = F::ONE; assert!(dig.is_none() || dig == Some(d)); dig = Some(d); } } for i in 0..lb { t[s * lb + i] = u(lim[a][i]); } } pr[24 + s] = F::from_i64(r.lc[s]); }
        for k in 0..3 { pr[21 + k] = F::from_i64(r.pc[k]); } pr[31] = F::from_i64(r.k);
        if let Some(d) = dig { pr[32] = u(d as u64); pr[33] = F::ONE; t[7 * lb] = u(p.dig[d] as u64); dm[d] += 1; }
        if lb == 32 { for (i, x) in qw(r).into_iter().enumerate() { t[7 * lb + 1 + i] = u(x); } } }
    let hc = nc.next_power_of_two().max(256); let cw = lb + 5 + if lb == 32 { 0 } else { 4 }; let mut cp = F::zero_vec(hc * 5); let mut ct = F::zero_vec(hc * cw); let mut s = 0u64;
    let tot: u64 = p.dig.iter().zip(&p.bsel).map(|(d, b)| if *b { *d as u64 } else { 0 }).sum();
    for i in 0..hc { cp[5 * i] = u(i as u64); let t = &mut ct[i * cw..][..cw]; if i >= p.nfix && i < nc { cp[5 * i + 1] = F::ONE; for j in 0..lb { t[j] = u(lim[i][j]); } t[lb] = u(mult[i]); }
        t[lb + 3] = u(s); if i < p.dig.len() { cp[5 * i + 2] = u(i as u64); cp[5 * i + 3] = F::ONE; cp[5 * i + 4] = F::from_bool(p.bsel[i]); t[lb + 1] = u(p.dig[i] as u64); t[lb + 2] = u(dm[i]); if p.bsel[i] { s += p.dig[i] as u64; } if lb != 32 { for k in 0..4 { t[lb + 5 + k] = u((p.dig[i] as u64 >> k) & 1); } } } }
    ct[(hc - 1) * cw + lb + 4] = u(tot).try_inverse().unwrap_or(F::ZERO);
    let fw = 3 + p.npub + lb; let mut fp = F::zero_vec(256 * fw); let mut ft = F::zero_vec(256 * (lb + 1));
    for i in 0..p.nfix { let r = &mut fp[i * fw..][..fw]; r[0] = u(i as u64); r[1] = F::ONE; if i < p.npub { r[3 + i] = F::ONE; } else { r[2] = F::ONE; for j in 0..lb { r[3 + p.npub + j] = u(lim[i][j]); } } for j in 0..lb { ft[i * (lb + 1) + j] = u(lim[i][j]); } ft[i * (lb + 1) + lb] = u(mult[i]); }
    let pv: Vec<F> = match pubs_override { Some(o) => o.iter().flat_map(|v| enc(v)).map(u).collect(), None => lim[..p.npub].iter().flatten().map(|x| u(*x)).collect() };
    let mm = |v, w| RowMajorMatrix::new(v, w);
    Built { airs: vec![T::Vm { pre: mm(pre, VP), lb }, T::Cell { pre: mm(cp, 5), lb }, T::Fix { pre: mm(fp, fw), lb, npub: p.npub }], traces: vec![mm(tr, vw), mm(ct, cw), mm(ft, lb + 1)], pvs: vec![vec![], vec![], pv], names: vec!["vm", "cell", "fix"] }
}
pub fn aux_table<F: PrimeField64>(aux: &[Aux], lim: &[Vec<u64>]) -> (T<F>, RowMajorMatrix<F>, Vec<usize>) {
    let mut pre = F::zero_vec(256 * AUXP); let mut t = F::zero_vec(256 * AUXW); let mut reads = vec![]; let u = |x: u64| F::from_u64(x);
    for (i, a) in aux.iter().enumerate() { let p = &mut pre[i * AUXP..][..AUXP]; let m = &mut t[i * AUXW..][..AUXW]; p[1] = F::ONE;
        match a { Aux::Canon { cell, par_a, par_b, ok } => { let v = &lim[*cell]; p[0] = u(*cell as u64); reads.push(*cell); p[2] = F::ONE; p[3] = F::from_i64(*par_a); p[4] = F::from_i64(*par_b); let mut okv = 0; if let Some(o) = ok { p[5] = u(*o as u64); p[6] = F::ONE; reads.push(*o); okv = lim[*o][0]; m[98] = u(okv); }
                let mut bw = 0i64; for j in 0..32 { m[j] = u(v[j]); let pm1 = if j == 0 { 236 } else { pl(j) }; let mut c = pm1 - v[j] as i64 - bw; let cy = (c < 0) as i64; c += 256 * cy; m[32 + j] = u(c as u64); m[64 + j] = u(cy as u64); bw = cy; }
                let par = par_a + par_b * okv as i64; m[96] = u(((v[0] as i64 - par).max(0) / 2) as u64); }
            Aux::Link { cell, base, sign, hi, hi_allowed } => { p[0] = u(*cell as u64); reads.push(*cell); p[7] = u(*base as u64); p[8] = F::from_i64(*sign); p[10] = F::from_bool(*hi_allowed); p[11] = F::ONE; m[97] = F::from_bool(*hi); for j in 0..32 { m[j] = u(lim[*cell][j]); } } } }
    (T::Aux { pre: RowMajorMatrix::new(pre, AUXP) }, RowMajorMatrix::new(t, AUXW), reads)
}
