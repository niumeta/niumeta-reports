use sig_check_rsa::verify_signature;
use compare_age::compare_age;
use data_check_expiry::check_expiry;
use passport_validity_check::{check_dg1_hash_within_sod, check_integrity_of_sod_within_sod_cert, PassportValidityContents};
fn main(dg1: [u8; 95], dg1_padded_length: u64, current_date: pub u64, min_age_required: pub u8, max_age_required: pub u8,
    passport_validity_contents: PassportValidityContents) {
    compare_age(dg1, min_age_required, max_age_required, current_date);
    check_expiry(dg1, current_date);
    check_dg1_hash_within_sod(dg1, dg1_padded_length, passport_validity_contents.econtent, passport_validity_contents.econtent_len, passport_validity_contents.dg1_hash_offset);
    check_integrity_of_sod_within_sod_cert(passport_validity_contents.signed_attributes, passport_validity_contents.signed_attributes_size as u32, passport_validity_contents.econtent, passport_validity_contents.econtent_len, passport_validity_contents.econtent_hash_offset);
    assert(verify_signature::<256, 0, 200, 32>(passport_validity_contents.dsc_pubkey, passport_validity_contents.dsc_signature, passport_validity_contents.dsc_barrett_mu, passport_validity_contents.dsc_rsa_exponent, passport_validity_contents.signed_attributes, passport_validity_contents.signed_attributes_size as u32, 0));
}
