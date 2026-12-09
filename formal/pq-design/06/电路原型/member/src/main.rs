// 成员侧：对 1 个元素做 462 次标量乘并编码（单线程）；另计 924 次合并由请求方做
use ark_ec::{AffineRepr, CurveGroup}; use ark_ff::PrimeField; use ark_serialize::{CanonicalDeserialize, CanonicalSerialize}; use curve25519_dalek::{ristretto::CompressedRistretto, scalar::Scalar, RistrettoPoint}; use std::{hint::black_box, time::Instant};
fn main() {
    let w = |i: u64| { let mut b = [0u8; 64]; for k in 0..8u64 { b[8 * k as usize..8 * k as usize + 8].copy_from_slice(&i.wrapping_mul(0x9e3779b97f4a7c15).wrapping_add(1).wrapping_mul(0xbf58476d1ce4e5b9 + k).to_le_bytes()); } b };
    let ks: Vec<Scalar> = (0..462).map(|i| Scalar::from_bytes_mod_order_wide(&w(i))).collect(); let b = RistrettoPoint::from_uniform_bytes(&w(999)).compress().to_bytes();
    let mut t = vec![]; for _ in 0..20 { let s = Instant::now(); let p = CompressedRistretto(black_box(b)).decompress().unwrap(); for k in &ks { black_box((p * k).compress()); } t.push(s.elapsed().as_secs_f64() * 1e3); } t.sort_by(f64::total_cmp); println!("ristretto255 462 mults ms med={:.2} min={:.2} max={:.2}", t[10], t[0], t[19]);
    type A = ark_ed_on_bn254::EdwardsAffine; type Fr = ark_ed_on_bn254::Fr; let ks: Vec<Fr> = (0..462).map(|i| Fr::from_le_bytes_mod_order(&w(i))).collect(); let mut b = vec![]; A::generator().serialize_compressed(&mut b).unwrap();
    let mut t = vec![]; for _ in 0..20 { let s = Instant::now(); let p = A::deserialize_compressed(&b[..]).unwrap(); for k in &ks { let mut o = [0u8; 32]; (p * k).into_affine().serialize_compressed(&mut o[..]).unwrap(); black_box(o); } t.push(s.elapsed().as_secs_f64() * 1e3); } t.sort_by(f64::total_cmp); println!("babyjubjub(arkworks, 非常数时间) 462 mults ms med={:.2} min={:.2} max={:.2}", t[10], t[0], t[19]);
}
