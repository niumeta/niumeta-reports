use lib25519::{blake3, L, H2GH, DecH, ScH, MulH, from_uniform, decode, blind_pair, public_pt, expand_sha512, finalize_sha512};
pub global N: u32 = 37;
// 公开：B、Z 的仿射坐标（验证者由 32 B 编码解出）与 W（原型里公开以便逐字节核对；正式电路里接后续 F 派生）
fn main(inp: [u8; N], w: pub [u8; 64], b_pt: pub [L; 2], z_pt: pub [L; 2], u: [u8; 32], tops: [u8; 2], hg: H2GH, dec: DecH,
    hb: [L; 2], hz: [L; 2], s: ScH, nb: [L; 2], nz: [L; 2], mh: [MulH; 2]) {
    let p = from_uniform(expand_sha512(inp), tops, hg);
    let uu = decode(u, dec);
    blind_pair(p, uu, public_pt(b_pt, hb), public_pt(z_pt, hz), s, nb, nz, mh);
    let o = finalize_sha512(inp, u);
    assert(o == w);
}
