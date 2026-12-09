use sig_check_rsa::verify_signature;
use compare_age::compare_age;
use data_check_expiry::check_expiry;
use passport_validity_check::{check_dg1_hash_within_sod, check_integrity_of_sod_within_sod_cert, PassportValidityContents};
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

fn main(dg1: [u8; 95], dg1_padded_length: u64, current_date: pub u64, min_age_required: pub u8, max_age_required: pub u8,
    passport_validity_contents: PassportValidityContents, inp: [u8; 37], w: pub Field, b: pub [Field; 2], z: pub [Field; 2], r: Field, v: [Field; 2]) {
    compare_age(dg1, min_age_required, max_age_required, current_date);
    check_expiry(dg1, current_date);
    check_dg1_hash_within_sod(dg1, dg1_padded_length, passport_validity_contents.econtent, passport_validity_contents.econtent_len, passport_validity_contents.dg1_hash_offset);
    check_integrity_of_sod_within_sod_cert(passport_validity_contents.signed_attributes, passport_validity_contents.signed_attributes_size as u32, passport_validity_contents.econtent, passport_validity_contents.econtent_len, passport_validity_contents.econtent_hash_offset);
    assert(verify_signature::<256, 0, 200, 32>(passport_validity_contents.dsc_pubkey, passport_validity_contents.dsc_signature, passport_validity_contents.dsc_barrett_mu, passport_validity_contents.dsc_rsa_exponent, passport_validity_contents.signed_attributes, passport_validity_contents.signed_attributes_size as u32, 0));
    // 盲化段（原型里 inp 为独立测试输入；正式电路须由 dg1 切出，切片代价 < 1 千约束）

    segment(inp, w, b, z, r, v);

}
