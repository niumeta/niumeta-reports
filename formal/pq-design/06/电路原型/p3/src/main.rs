mod airs; mod ec5; mod ed; mod prog; mod sha;
use airs::*; use num_bigint::{BigInt, BigUint}; use p3_batch_stark::{ProverData, StarkInstance, prove_batch, verify_batch}; use p3_challenger::DuplexChallenger; use p3_commit::ExtensionMmcs; use p3_dft::Radix2DitParallel;
use p3_field::{Field, PrimeField64, extension::BinomialExtensionField}; use p3_fri::{FriParameters, HidingFriPcs}; use p3_goldilocks::{Goldilocks, Poseidon2Goldilocks}; use p3_koala_bear::{KoalaBear, Poseidon2KoalaBear};
use p3_matrix::{Matrix, dense::RowMajorMatrix}; use p3_merkle_tree::MerkleTreeHidingMmcs; use p3_symmetric::{PaddingFreeSponge, TruncatedPermutation}; use p3_uni_stark::StarkConfig; use prog::*; use rand::{SeedableRng, rngs::{SmallRng, StdRng}}; use std::time::Instant;
fn hx(s: &str) -> Vec<u8> { (0..s.len() / 2).map(|i| u8::from_str_radix(&s[2 * i..2 * i + 2], 16).unwrap()).collect() }
macro_rules! runner { ($name:ident, $F:ty, $P:ty, $W:literal, $R:literal, $O:literal, $E:literal) => {
    /// 返回是否通过；bench=false 时只做一次正反判定
    fn $name(b: &Built<$F>, reps: usize) -> bool {
        type P = $P; type H = PaddingFreeSponge<P, $W, $R, $O>; type C = TruncatedPermutation<P, 2, $O, $W>; type Pk = <$F as Field>::Packing; type M = MerkleTreeHidingMmcs<Pk, Pk, H, C, StdRng, 2, $O, 4>; type E = BinomialExtensionField<$F, $E>; type CM = ExtensionMmcs<$F, E, M>; type Pcs = HidingFriPcs<$F, Radix2DitParallel<$F>, M, CM, StdRng>;
        let q: usize = std::env::var("Q").ok().and_then(|x| x.parse().ok()).unwrap_or(108); let lb: usize = std::env::var("LB").ok().and_then(|x| x.parse().ok()).unwrap_or(2);
        let mk = |seed: u64| { let perm = P::new_from_rng_128(&mut SmallRng::seed_from_u64(1)); let m = M::new(H::new(perm.clone()), C::new(perm.clone()), 0, StdRng::seed_from_u64(seed)); let fri = FriParameters { log_blowup: lb, log_final_poly_len: 0, max_log_arity: 3, num_queries: q, batch_proof_of_work_bits: 16, commit_proof_of_work_bits: 0, query_proof_of_work_bits: 20, mmcs: CM::new(m.clone()) };
            StarkConfig::<_, E, _>::new(Pcs::new(Radix2DitParallel::default(), m, fri, 4, StdRng::seed_from_u64(seed + 1)), DuplexChallenger::<$F, P, $W, $R>::new(perm)) };
        let cfg = mk(7); let ins: Vec<_> = b.airs.iter().zip(&b.traces).zip(&b.pvs).map(|((a, t), p)| StarkInstance { air: a, trace: t, public_values: p.clone() }).collect();
        let t = Instant::now(); let pd = ProverData::from_instances(&cfg, &ins).unwrap(); let setup = t.elapsed(); let mut ok = true; let mut times = vec![]; let mut vt = vec![]; let mut size = 0;
        for _ in 0..reps { let t = Instant::now(); let pr = prove_batch(&cfg, &ins, &pd); times.push(t.elapsed().as_secs_f64() * 1e3);
            match pr { Err(e) => { if reps > 1 { println!("prove err {e:?}"); } ok = false } Ok(pr) => { let bytes = postcard::to_allocvec(&pr).unwrap(); size = bytes.len(); let t = Instant::now(); let r = verify_batch(&cfg, &b.airs, &pr, &b.pvs, &pd.common); vt.push(t.elapsed().as_secs_f64() * 1e3); if let Err(e) = &r { if std::env::var("SHOW").is_ok() { println!("  verify: {:.160}", format!("{e:?}")); } } ok &= r.is_ok(); } } }
        if reps > 1 { times.sort_by(f64::total_cmp); vt.sort_by(f64::total_cmp); println!("RESULT threads={} lb={lb} q={q} setup_ms={:.1} prove_ms_min/med/max={:.1}/{:.1}/{:.1} verify_ms={:.2} proof_bytes={size} ok={ok}", std::env::var("RAYON_NUM_THREADS").unwrap_or_default(), setup.as_secs_f64() * 1e3, times[0], times[reps / 2], times[reps - 1], vt[vt.len() / 2]); }
        ok } } }
runner!(run_kb, KoalaBear, Poseidon2KoalaBear<16>, 16, 8, 8, 4);
runner!(run_gl, Goldilocks, Poseidon2Goldilocks<8>, 8, 4, 4, 2);
fn bytes32(v: &ed::F) -> Vec<u64> { let mut b = v.0.to_bytes_le(); b.resize(32, 0); b.into_iter().map(|x| x as u64).collect() }
fn qw(p: &Prog<ed::F>, r: &Row) -> Vec<u64> {
    let v = |s: usize| r.ops[s].map(|o| bytes32(&p.v(o))).unwrap_or(vec![0; 32]); let l: Vec<Vec<u64>> = (0..7).map(v).collect(); let mut c = vec![0i64; 64];
    for k in 0..3 { if r.pc[k] != 0 { for i in 0..32 { for j in 0..32 { c[i + j] += r.pc[k] * (l[2 * k][i] * l[2 * k + 1][j]) as i64; } } } } for s in 0..7 { for i in 0..32 { c[i] += r.lc[s] * l[s][i] as i64; } } c[0] += r.k;
    let mut t = BigInt::from(0); for i in (0..64).rev() { t = t * 256 + c[i]; } let pp = BigInt::from(ed::P.clone()); let q: BigInt = num_integer::Integer::div_floor(&t, &pp); // 错误见证时余数非零，约束会失败
    let qs: BigUint = BigInt::from(q + (BigInt::from(8) << 256usize)).to_biguint().unwrap(); let mut qb = qs.to_bytes_le(); qb.resize(QL, 0);
    for i in 0..QL { for j in 0..32 { if i + j < 64 { c[i + j] -= qb[i] as i64 * pl(j); } } } for j in 0..32 { c[32 + j] += 8 * pl(j); }
    let mut o: Vec<u64> = qb.iter().map(|x| *x as u64).collect(); let mut w = 0i64; // c_i = w_{i-1} - 256 w_i
    for i in 0..WL { w = (w - c[i]).div_euclid(256); let e = (w + (1 << 15)).clamp(0, 65535) as u64; o.push(e & 255); o.push(e >> 8); } o
}
fn add_bytes(b: &mut Built<KoalaBear>) { // 统计全部字节查找次数，补 Byte 表
    let mut m = vec![0u64; 256]; let mut hit = |x: u64| if x < 256 { m[x as usize] += 1 };
    for (a, t) in b.airs.iter().zip(&b.traces) { for r in 0..t.height() { let r = &t.values[r * t.width..][..t.width]; let g = |i: usize| r[i].as_canonical_u64(); match a {
        T::Vm { .. } => for i in 225..t.width { hit(g(i)) }, T::Cell { .. } => { for i in 0..32 { hit(g(i)) } hit(g(33)); hit(16 * g(33)); } T::Aux { .. } => { for i in 32..64 { hit(g(i)) } hit(g(96)); hit(2 * g(96)); } _ => {} } } }
    if let Some(i) = b.names.iter().position(|n| *n == "aux") { let T::Aux { pre } = &b.airs[i] else { panic!() }; for r in 0..256 { hit(2 * pre.values[r * AUXP + 11].as_canonical_u64() * b.traces[i].values[r * AUXW + 31].as_canonical_u64()); } }
    b.airs.push(T::Byte); b.traces.push(RowMajorMatrix::new(m.into_iter().map(KoalaBear::from_u64).collect(), 1)); b.pvs.push(vec![]); b.names.push("byte");
}
use p3_field::PrimeCharacteristicRing;
struct Vecs { inp: Vec<u8>, xo: usize, r: BigUint, b: [u8; 32], z: [u8; 32], u: [u8; 32], w: Vec<u8> }
fn read(path: &str) -> Vecs { let s = std::fs::read_to_string(path).unwrap(); let l: Vec<Vec<u8>> = s.lines().map(hx).collect(); Vecs { xo: l[6][0] as usize, inp: l[0].clone(), r: BigUint::from_bytes_le(&l[1]), b: l[2].clone().try_into().unwrap(), z: l[3].clone().try_into().unwrap(), u: l[4].clone().try_into().unwrap(), w: l[5].clone() } }
fn ristretto(v: &Vecs, bad: &str) -> Built<KoalaBear> {
    let mut u = v.u; if bad == "u" { u[3] ^= 1; } let (uni, w, sa, st) = sha::build::<KoalaBear>(&v.inp, v.xo, &v.u); if bad.is_empty() { assert_eq!(&w[..], &v.w[..], "W 与向量不符"); }
    let mut uni2 = uni; if bad == "uni" || bad == "uni_c" { uni2[5] ^= 1; } let mut r = v.r.clone(); if bad == "r" { r += 1u32; }
    let mut o = ed::build(&uni2, &r, &v.b, &v.z, &u, bad.is_empty() || bad.ends_with("_c"), bad.ends_with("_c"), bad == "sign_c"); let mut st = st; let mut pubw = v.w.clone();
    match bad { "digit" => { o.p.dig[20] ^= 1; } "cell" => { let n = o.p.cells.len() / 2; o.p.cells[n] = o.p.cells[n].add(&ed::F::int(1)); } "b0" => { for d in &mut o.p.dig { *d = 0; } } "sha" => { let i = 100 * SHW + 7; st.values[i] = KoalaBear::ONE - st.values[i]; } "W" => pubw[0] ^= 1,
        "sign" => { for a in &o.aux { if let ed::Aux::Canon { cell, ok: Some(_), .. } = a { o.p.cells[*cell] = o.p.cells[*cell].neg(); break; } } } _ => {} }
    let mut lim: Vec<Vec<u64>> = o.p.cells.iter().map(bytes32).collect(); let _ = &mut lim; let (aa, at, reads) = aux_table::<KoalaBear>(&o.aux, &lim);
    let ov = (bad == "B").then(|| { let mut c = o.p.cells[..4].to_vec(); c.swap(0, 2); c.swap(1, 3); c });
    let p = &o.p; let mut b = tables::<KoalaBear, _>(p, 32, bytes32, &reads, |r| qw(p, r), ov); b.airs.push(aa); b.traces.push(at); b.pvs.push(vec![]); b.names.push("aux"); b.airs.push(sa); b.traces.push(st); b.pvs.push(pubw.iter().map(|x| KoalaBear::from_u64(*x as u64)).collect()); b.names.push("sha512"); add_bytes(&mut b);
    if bad.is_empty() { println!("segments(cumulative rows)={:?} cells={}", o.seg, p.cells.len()); } b
}
fn shape<F: Field>(b: &Built<F>) { let mut tot = 0; for ((a, t), n) in b.airs.iter().zip(&b.traces).zip(&b.names) { let c = t.width * t.height(); tot += c; println!("  table {n:8} rows={:5} main_cols={:4} pre_cols={:3} main_cells={c}", t.height(), t.width, p3_air::BaseAir::<F>::preprocessed_width(a)); } println!("  main cells total={tot}"); }
fn main() {
    let a: Vec<String> = std::env::args().collect(); let reps: usize = std::env::var("REPS").ok().and_then(|x| x.parse().ok()).unwrap_or(5);
    match a[1].as_str() {
        "ristretto" => { let v = read(&a[2]); let t = Instant::now(); let b = ristretto(&v, ""); println!("trace_ms={:.1}（含 BigUint 参考算术，未优化）", t.elapsed().as_secs_f64() * 1e3); shape(&b); assert!(run_kb(&b, reps)); }
        "neg" => { let v = read(&a[2]); println!("honest accepted={}", run_kb(&ristretto(&v, ""), 1)); for bad in ["u", "uni", "r", "digit", "cell", "b0", "sha", "W", "sign", "B", "uni_c", "sign_c"] { let b = ristretto(&v, bad); println!("bad={bad:6} accepted={}", run_kb(&b, 1)); } }
        "ecgfp5" => { let (p, seg) = ec5::build(true); println!("segments(cumulative rows)={seg:?} cells={}", p.cells.len()); let b = tables::<Goldilocks, _>(&p, 5, |v| v.0.to_vec(), &[], |_| vec![], None); shape(&b); assert!(run_gl(&b, reps));
            let (mut p, _) = ec5::build(true); let n = p.cells.len() / 2; p.cells[n].0[0] ^= 1; println!("bad=cell accepted={}", run_gl(&tables::<Goldilocks, _>(&p, 5, |v| v.0.to_vec(), &[], |_| vec![], None), 1)); let (mut p, _) = ec5::build(true); p.dig[9] ^= 1; println!("bad=digit accepted={}", run_gl(&tables::<Goldilocks, _>(&p, 5, |v| v.0.to_vec(), &[], |_| vec![], None), 1)); }
        "sec" => { // 可证位数（p3-security）；形状按实测表估：最大迹 2^12（含零知识加倍），批合并函数数偏大取
            use p3_security::{grinding::GrindingSites, logup::{self, LogUpAir}, shape::{InstanceShape, StarkAirParams}, stark::proven_security_report};
            for (name, bits, cols, inter, width) in [("ristretto KoalaBear^4", 124usize, 4000usize, 480usize, 33usize), ("ecgfp5 Goldilocks^2", 128, 400, 12, 6)] { for (lb, q) in [(2, 108), (3, 72), (2, 128)] {
                let fri: FriParameters<()> = FriParameters { log_blowup: lb, log_final_poly_len: 0, max_log_arity: 3, num_queries: q, batch_proof_of_work_bits: 16, commit_proof_of_work_bits: 0, query_proof_of_work_bits: 20, mmcs: () };
                let shape = InstanceShape { log_trace_length: 12, modulus_bits: bits, collision_resistance: 124, num_batched_functions: cols }; let air = StarkAirParams { num_constraints: 4000, max_constraint_degree: 5, num_quotient_chunks: 8, max_combo: 2 };
                let g = GrindingSites::NONE; let l = logup::security_term(&LogUpAir { num_interactions: inter, max_message_width: width }, &shape, &g).unwrap(); let r = proven_security_report(&fri.security_regime(), &air, &shape, &[l], &g); println!("{name} lb={lb} q={q}: proven {:.1} bits, binding {:?}", r.security_bits(), r.binding().1.label); } } }
        _ => panic!() }
}
