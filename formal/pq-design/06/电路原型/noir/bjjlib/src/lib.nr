pub use babyjubjub::BabyJubJubPoint as Pt;
use babyjubjub::hash_to_curve::encode;
pub fn pack<let N: u32>(b: [u8; N]) -> [Field; 2] {
    std::static_assert(N <= 62, "two limbs");
    let mut o = [0; 2];
    for i in 0..N { o[i / 31] = o[i / 31] * 256 + b[i] as Field; }
    o
}
fn h4(a: [Field; 4]) -> [Field; 4] { std::hash::poseidon2_permutation(a) }
// 两次独立映射相加（随机预言机型哈希到群）；encode 内含一次哈希与余因子清除
pub fn h2g(m: [Field; 2], n: Field) -> Pt {
    let s = h4([m[0], m[1], n, 0x424a4a31]);
    let (x1, y1) = encode(s[0] + m[0]);
    let (x2, y2) = encode(s[1] + m[1]);
    Pt::new(x1, y1).add(Pt::new(x2, y2))
}
pub fn out(m: [Field; 2], n: Field, u: Pt) -> Field {
    let s = h4([m[0], m[1], n, 0x424a4a32]);
    h4([s[0] + u.x, s[1] + u.y, s[2], s[3]])[0]
}
pub fn mul8(v: Pt) -> Pt { v.double().double().double() }
