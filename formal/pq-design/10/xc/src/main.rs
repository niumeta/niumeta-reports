use std::time::Instant;
use sha2::{Digest,Sha256};
const M:&[u8]=b"NiuMeta_Canary_Point_v1"; const MSG:&[u8]=b"NiuMeta_Canary_Message_v1";
const BD:&[u8]=b"NiuMeta_Canary_v1_BLS12381G2_XMD:SHA-256_SSWU_RO_";
fn main(){
 {use p256::{NistP256,elliptic_curve::hash2curve::{GroupDigest,ExpandMsgXmd},elliptic_curve::sec1::ToEncodedPoint};
  let p=NistP256::hash_from_bytes::<ExpandMsgXmd<Sha256>>(&[M],&[b"NiuMeta_Canary_v1_P256_XMD:SHA-256_SSWU_RO_"]).unwrap();
  println!("p256 {}",hex::encode(p.to_affine().to_encoded_point(true).as_bytes()));}
 {use k256::{Secp256k1,elliptic_curve::hash2curve::{GroupDigest,ExpandMsgXmd},elliptic_curve::sec1::ToEncodedPoint};
  let p=Secp256k1::hash_from_bytes::<ExpandMsgXmd<Sha256>>(&[M],&[b"NiuMeta_Canary_v1_secp256k1_XMD:SHA-256_SSWU_RO_"]).unwrap();
  println!("k256 {}",hex::encode(p.to_affine().to_encoded_point(true).as_bytes()));}
 unsafe{let d=b"NiuMeta_Canary_v1_BLS12381G1_XMD:SHA-256_SSWU_RO_";let mut p=blst::blst_p1::default();
  blst::blst_hash_to_g1(&mut p,M.as_ptr(),M.len(),d.as_ptr(),d.len(),std::ptr::null(),0);let mut o=[0u8;48];blst::blst_p1_compress(o.as_mut_ptr(),&p);println!("g1   {}",hex::encode(o));}
 {let b:[u8;32]=hex::decode("f7de20f4c6d416a4f239543d948c2208ffb3280e61f6e8ad864ca77b8640087d").unwrap().try_into().unwrap();
  let p=curve25519_dalek::edwards::CompressedEdwardsY(b).decompress().unwrap();println!("ed   canonical={} torsion_free={} small={}",p.compress().0==b,p.is_torsion_free(),p.is_small_order());}
 // 已知私钥的测试点正向量（只用于测试构建）：私钥 = SHA-256("NiuMeta_Canary_TestKey")
 let sk:[u8;32]=Sha256::digest(b"NiuMeta_Canary_TestKey").into();
 {use ed25519_dalek::{SigningKey,Signer};let k=SigningKey::from_bytes(&sk);let s=k.sign(MSG);k.verifying_key().verify_strict(MSG,&s).unwrap();println!("T1 pk {}\n   sig {}",hex::encode(k.verifying_key().to_bytes()),hex::encode(s.to_bytes()));}
 {use p256::ecdsa::{SigningKey,Signature,signature::Signer};let k=SigningKey::from_bytes(&sk.into()).unwrap();let s:Signature=k.sign(MSG);let s=s.normalize_s().unwrap_or(s);println!("T2 pk {}\n   sig {}",hex::encode(k.verifying_key().to_encoded_point(true).as_bytes()),hex::encode(s.to_bytes()));}
 {use k256::ecdsa::{SigningKey,Signature,signature::Signer};let k=SigningKey::from_bytes(&sk.into()).unwrap();let s:Signature=k.sign(MSG);let s=s.normalize_s().unwrap_or(s);println!("T3 pk {}\n   sig {}",hex::encode(k.verifying_key().to_encoded_point(true).as_bytes()),hex::encode(s.to_bytes()));}
 {let mut z=sk;z[0]=0;let k=blst::min_pk::SecretKey::from_bytes(&z).unwrap();let s=k.sign(MSG,BD,&[]);let p=k.sk_to_pk();assert_eq!(s.verify(true,MSG,BD,&[],&p,true),blst::BLST_ERROR::BLST_SUCCESS);println!("T4 pk {}\n   sig {}",hex::encode(p.compress()),hex::encode(s.compress()));}
 {use slh_dsa::*;use slh_dsa::signature::Keypair;
  let k=SigningKey::<Sha2_128s>::slh_keygen_internal(&[1u8;16],&[2u8;16],&[3u8;16]);let t=Instant::now();let n=5;let mut s=None;for i in 0..n{s=Some(k.try_sign_with_context(&[i as u8],b"c",None).unwrap());}println!("128s sign {:?}",t.elapsed()/n);
  let v=k.verifying_key();let s=s.unwrap();let t=Instant::now();for _ in 0..200{v.try_verify_with_context(&[4u8],b"c",&s).unwrap();}println!("128s verify {:?}",t.elapsed()/200);
  let k=SigningKey::<Sha2_256s>::slh_keygen_internal(&[1u8;32],&[2u8;32],&[3u8;32]);let t=Instant::now();let s=k.try_sign_with_context(&[1u8],b"c",None).unwrap();println!("256s sign {:?}",t.elapsed());
  let v=k.verifying_key();let t=Instant::now();for _ in 0..50{v.try_verify_with_context(&[1u8],b"c",&s).unwrap();}println!("256s verify {:?}",t.elapsed()/50);}
}
