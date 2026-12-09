//! The only `unsafe` in the rule crate: thin, fully-initialised calls into supranational blst (P3-B §4.2: R0 side
//! uses blst; in the guest the RISC Zero `blst` fork whose field arithmetic calls the standard bigint2 accelerator).
//! Every function takes / returns plain values; no pointer escapes.
#![allow(unsafe_code)]

use blst::{
    blst_p1, blst_p1_add_or_double_affine, blst_p1_affine, blst_p1_affine_compress, blst_p1_affine_in_g1,
    blst_p1_affine_is_inf, blst_p1_affine_serialize, blst_p1_deserialize, blst_p1_from_affine, blst_p1_is_inf,
    blst_p1_to_affine, blst_p2, blst_p2_affine, blst_p2_affine_compress, blst_p2_affine_in_g2,
    blst_p2_affine_is_inf, blst_p2_affine_serialize, blst_p2_deserialize, blst_p2_from_affine, blst_p2_to_affine,
    blst_hash_to_g2, blst_fp_from_bendian, blst_bendian_from_fp, BLST_ERROR,
};

/// G1 affine from the 96-byte uncompressed big-endian encoding (flags must be clear). blst checks both coordinates
/// `< p` and the curve equation (`POINTonE1_Deserialize_BE`); it does **not** check the subgroup.
pub fn p1_deserialize(xy: &[u8; 96]) -> Option<blst_p1_affine> {
    let mut a = blst_p1_affine::default();
    let r = unsafe { blst_p1_deserialize(&mut a, xy.as_ptr()) };
    (r == BLST_ERROR::BLST_SUCCESS).then_some(a)
}
/// 96-byte uncompressed encoding.
pub fn p1_serialize(a: &blst_p1_affine) -> [u8; 96] {
    let mut o = [0u8; 96];
    unsafe { blst_p1_affine_serialize(o.as_mut_ptr(), a) };
    o
}
/// 48-byte compressed encoding.
pub fn p1_compress(a: &blst_p1_affine) -> [u8; 48] {
    let mut o = [0u8; 48];
    unsafe { blst_p1_affine_compress(o.as_mut_ptr(), a) };
    o
}
/// Subgroup membership.
pub fn p1_in_g1(a: &blst_p1_affine) -> bool {
    unsafe { blst_p1_affine_in_g1(a) }
}
/// Point at infinity?
pub fn p1_affine_is_inf(a: &blst_p1_affine) -> bool {
    unsafe { blst_p1_affine_is_inf(a) }
}
/// Point at infinity?
pub fn p1_is_inf(a: &blst_p1) -> bool {
    unsafe { blst_p1_is_inf(a) }
}
/// `acc + b` (complete: handles doubling and infinity).
pub fn p1_add_affine(acc: &blst_p1, b: &blst_p1_affine) -> blst_p1 {
    let mut o = blst_p1::default();
    unsafe { blst_p1_add_or_double_affine(&mut o, acc, b) };
    o
}
/// Projective → affine.
pub fn p1_to_affine(p: &blst_p1) -> blst_p1_affine {
    let mut o = blst_p1_affine::default();
    unsafe { blst_p1_to_affine(&mut o, p) };
    o
}
/// Affine → projective.
pub fn p1_from_affine(a: &blst_p1_affine) -> blst_p1 {
    let mut o = blst_p1::default();
    unsafe { blst_p1_from_affine(&mut o, a) };
    o
}

/// G2 affine from the 192-byte uncompressed encoding (flags clear): canonical coordinates and on curve.
pub fn p2_deserialize(xy: &[u8; 192]) -> Option<blst_p2_affine> {
    let mut a = blst_p2_affine::default();
    let r = unsafe { blst_p2_deserialize(&mut a, xy.as_ptr()) };
    (r == BLST_ERROR::BLST_SUCCESS).then_some(a)
}
/// 96-byte compressed encoding.
pub fn p2_compress(a: &blst_p2_affine) -> [u8; 96] {
    let mut o = [0u8; 96];
    unsafe { blst_p2_affine_compress(o.as_mut_ptr(), a) };
    o
}
/// Subgroup membership.
pub fn p2_in_g2(a: &blst_p2_affine) -> bool {
    unsafe { blst_p2_affine_in_g2(a) }
}
/// Point at infinity?
pub fn p2_affine_is_inf(a: &blst_p2_affine) -> bool {
    unsafe { blst_p2_affine_is_inf(a) }
}
/// Affine → projective.
pub fn p2_from_affine(a: &blst_p2_affine) -> blst_p2 {
    let mut o = blst_p2::default();
    unsafe { blst_p2_from_affine(&mut o, a) };
    o
}
/// Projective → affine.
pub fn p2_to_affine(p: &blst_p2) -> blst_p2_affine {
    let mut o = blst_p2_affine::default();
    unsafe { blst_p2_to_affine(&mut o, p) };
    o
}
/// 192-byte uncompressed encoding.
pub fn p2_serialize(a: &blst_p2_affine) -> [u8; 192] {
    let mut o = [0u8; 192];
    unsafe { blst_p2_affine_serialize(o.as_mut_ptr(), a) };
    o
}
/// RFC 9380 hash_to_curve for G2 (blst; used inside `Pairing` by the guest, exposed here for test vectors).
pub fn hash_to_g2(msg: &[u8], dst: &[u8]) -> blst_p2_affine {
    let mut p = blst_p2::default();
    unsafe { blst_hash_to_g2(&mut p, msg.as_ptr(), msg.len(), dst.as_ptr(), dst.len(), core::ptr::null(), 0) };
    p2_to_affine(&p)
}
/// G1 affine from `x ‖ y` (big-endian, each `< p` already checked by the caller) **without** any curve check:
/// the native mirror of the guest's table read (P3-B V1.1 §2.2.2 forbids curve / subgroup checks there).
pub fn p1_affine_unchecked(xy: &[u8; 96]) -> blst_p1_affine {
    let mut a = blst_p1_affine::default();
    unsafe {
        blst_fp_from_bendian(&mut a.x, xy.as_ptr());
        blst_fp_from_bendian(&mut a.y, xy[48..].as_ptr());
    }
    a
}
/// `x ‖ y` big-endian of an affine point, no flags (inverse of [`p1_affine_unchecked`]).
pub fn p1_xy_raw(a: &blst_p1_affine) -> [u8; 96] {
    let mut o = [0u8; 96];
    unsafe {
        blst_bendian_from_fp(o.as_mut_ptr(), &a.x);
        blst_bendian_from_fp(o[48..].as_mut_ptr(), &a.y);
    }
    o
}
