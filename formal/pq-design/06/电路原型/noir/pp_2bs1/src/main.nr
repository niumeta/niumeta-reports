use compare_age::compare_age;
use data_check_expiry::check_expiry;
use passport_validity_check::{check_dg1_hash_within_sod, check_passport_validity, PassportValidityContents};
use lib25519::{blake3, L, H2GH, DecH, ScH, MulH, from_uniform, decode, blind_pair, public_pt, expand_sha512, finalize_sha512};
global N: u32 = 37;
// 公开：B、Z 的仿射坐标（验证者由 32 B 编码解出）与 W（原型里公开以便逐字节核对；正式电路里接后续 F 派生）

fn main(dg1: [u8; 95], dg1_padded_length: u64, current_date: pub u64, min_age_required: pub u8, max_age_required: pub u8,
    passport_validity_contents: PassportValidityContents, inp: [u8; N], w: pub [u8; 32], b_pt: pub [L; 2], z_pt: pub [L; 2], u: [u8; 32], tops: [u8; 2], hg: H2GH, dec: DecH,
    hb: [L; 2], hz: [L; 2], s: ScH, nb: [L; 2], nz: [L; 2], mh: [MulH; 2], inp_2: [u8; N], w_2: pub [u8; 32], b_pt_2: pub [L; 2], z_pt_2: pub [L; 2], u_2: [u8; 32], tops_2: [u8; 2], hg_2: H2GH, dec_2: DecH,
    hb_2: [L; 2], hz_2: [L; 2], s_2: ScH, nb_2: [L; 2], nz_2: [L; 2], mh_2: [MulH; 2]) {
    compare_age(dg1, min_age_required, max_age_required, current_date);
    check_expiry(dg1, current_date);
    check_dg1_hash_within_sod(dg1, dg1_padded_length, passport_validity_contents.econtent, passport_validity_contents.econtent_len, passport_validity_contents.dg1_hash_offset);
    check_passport_validity(passport_validity_contents);
    // 盲化段（原型里 inp 为独立测试输入；正式电路须由 dg1 切出，切片代价 < 1 千约束）

{
    let p = from_uniform(blake3::xof64(inp), tops, hg);
    let uu = decode(u, dec);
    blind_pair(p, uu, public_pt(b_pt, hb), public_pt(z_pt, hz), s, nb, nz, mh);
    let mut t = [0; N + 32];
    for i in 0..N { t[i] = inp[i]; }
    for i in 0..32 { t[N + i] = u[i]; }
    let o = blake3::derive2(blake3::CTXKEY, t);
    assert(o == w);

}
{
    let (inp, w, b_pt, z_pt, u, tops, hg, dec, hb, hz, s, nb, nz, mh) = (inp_2, w_2, b_pt_2, z_pt_2, u_2, tops_2, hg_2, dec_2, hb_2, hz_2, s_2, nb_2, nz_2, mh_2);
    let p = from_uniform(blake3::xof64(inp), tops, hg);
    let uu = decode(u, dec);
    blind_pair(p, uu, public_pt(b_pt, hb), public_pt(z_pt, hz), s, nb, nz, mh);
    let mut t = [0; N + 32];
    for i in 0..N { t[i] = inp[i]; }
    for i in 0..32 { t[N + i] = u[i]; }
    let o = blake3::derive2(blake3::CTXKEY, t);
    assert(o == w);

}
}
