//! 固定程序的“域寄存器机”：单元一次写入、多次读取；每行约束一条二次关系 ≡ 0。
#[derive(Clone, Copy, PartialEq, Debug)]
pub enum Op { C(usize), D { base: usize, dig: usize } } // D：地址 = base + 3·digit[dig]
pub trait Fe: Clone + PartialEq {
    fn int(v: i64) -> Self; fn add(&self, o: &Self) -> Self; fn mul(&self, o: &Self) -> Self; fn neg(&self) -> Self; fn inv(&self) -> Self;
    fn sub(&self, o: &Self) -> Self { self.add(&o.neg()) }
    fn is0(&self) -> bool { *self == Self::int(0) }
}
#[derive(Clone, Default)]
pub struct Row { pub ops: [Option<Op>; 7], pub pc: [i64; 3], pub lc: [i64; 7], pub k: i64 }
pub struct Prog<V> { pub cells: Vec<V>, pub nfix: usize, pub npub: usize, pub dig: Vec<u8>, pub bsel: Vec<bool>, pub rows: Vec<Row>, pub strict: bool }
impl<V: Fe> Prog<V> {
    pub fn new(publics: Vec<V>, consts: Vec<V>) -> Self {
        let npub = publics.len(); let mut cells = publics; cells.extend(consts); let nfix = cells.len();
        Prog { cells, nfix, npub, dig: vec![], bsel: vec![], rows: vec![], strict: true }
    }
    pub fn cell(&mut self, v: V) -> usize { self.cells.push(v); self.cells.len() - 1 }
    pub fn place(&mut self, at: Option<usize>, v: V) -> Op { match at { Some(a) => { self.cells[a] = v; Op::C(a) } None => Op::C(self.cell(v)) } }
    pub fn addr(&self, o: Op) -> usize { match o { Op::C(a) => a, Op::D { base, dig } => base + 3 * self.dig[dig] as usize } }
    pub fn v(&self, o: Op) -> V { self.cells[self.addr(o)].clone() }
    pub fn rel(&mut self, ps: &[(i64, Op, Op)], ls: &[(i64, Op)], k: i64) {
        let mut r = Row { k, ..Default::default() };
        for (i, p) in ps.iter().enumerate() { r.pc[i] = p.0; r.ops[2 * i] = Some(p.1); r.ops[2 * i + 1] = Some(p.2); }
        for &(c, o) in ls {
            let s = r.ops.iter().position(|x| *x == Some(o)).unwrap_or_else(|| r.ops.iter().rposition(|x| x.is_none()).expect("slots"));
            r.ops[s] = Some(o); r.lc[s] += c;
        }
        if self.strict { assert!(self.eval(&r).is0(), "relation violated at row {}", self.rows.len()); }
        self.rows.push(r);
    }
    pub fn eval(&self, r: &Row) -> V {
        let mut t = V::int(r.k);
        for i in 0..3 { if r.pc[i] != 0 { t = t.add(&V::int(r.pc[i]).mul(&self.v(r.ops[2 * i].unwrap()).mul(&self.v(r.ops[2 * i + 1].unwrap())))); } }
        for i in 0..7 { if r.lc[i] != 0 { t = t.add(&V::int(r.lc[i]).mul(&self.v(r.ops[i].unwrap()))); } }
        t
    }
    /// 新单元 = Σ c·a·b + Σ c·l + k
    pub fn def(&mut self, ps: &[(i64, Op, Op)], ls: &[(i64, Op)], k: i64) -> Op {
        let mut t = V::int(k);
        for p in ps { t = t.add(&V::int(p.0).mul(&self.v(p.1).mul(&self.v(p.2)))); }
        for l in ls { t = t.add(&V::int(l.0).mul(&self.v(l.1))); }
        let o = Op::C(self.cell(t)); let mut l2 = ls.to_vec(); l2.push((-1, o)); self.rel(ps, &l2, k); o
    }
    pub fn mul(&mut self, a: Op, b: Op) -> Op { self.def(&[(1, a, b)], &[], 0) }
    pub fn nonzero(&mut self, a: Op) { let i = Op::C(self.cell(self.v(a).inv())); self.rel(&[(1, a, i)], &[], -1); }
    pub fn digits(&mut self, ds: &[u8], is_b: bool) -> usize { let s = self.dig.len(); self.dig.extend_from_slice(ds); self.bsel.extend(ds.iter().map(|_| is_b)); s }
}
