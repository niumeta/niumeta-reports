use bjjlib::{h2g, mul8, out, pack, Pt};
// BN254 标量域原生曲线（Baby Jubjub）+ Poseidon2。U = 8V 强制落在素数阶子群；B、Z 的子群检查由验证者在电路外做。
pub fn segment<let N: u32>(inp: [u8; N], w: Field, b: [Field; 2], z: [Field; 2], r: Field, v: [Field; 2]) {
    let m = pack(inp);
    let bits = Pt::validate_scalar_field_with_bits(r);
    let p = h2g(m, N as Field);
    let vv = Pt::new(v[0], v[1]);
    assert(vv.is_on_curve());
    let u = mul8(vv);
    let bb = p.scalar_mul_bits(bits);
    let zz = u.scalar_mul_bits(bits);
    assert((bb.x == b[0]) & (bb.y == b[1]) & (zz.x == z[0]) & (zz.y == z[1]));
    assert(out(m, N as Field, u) == w);
}
fn main(inp: [u8; 37], w: pub Field, b: pub [Field; 2], z: pub [Field; 2], r: Field, v: [Field; 2]) {
    segment(inp, w, b, z, r, v);
}
