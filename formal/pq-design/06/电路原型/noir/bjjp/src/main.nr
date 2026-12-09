use bjjlib::{h2g, mul8, out, pack, Pt};
// 只用来产生测试见证：返回 P、V、B、Z、W
fn main(inp: [u8; 37], r: Field, s8: Field) -> pub [Field; 9] {
    let m = pack(inp);
    let p = h2g(m, 37);
    let v = p.scalar_mul(s8);
    let u = mul8(v);
    let b = p.scalar_mul(r);
    let z = u.scalar_mul(r);
    [p.x, p.y, v.x, v.y, b.x, b.y, z.x, z.y, out(m, 37, u)]
}
