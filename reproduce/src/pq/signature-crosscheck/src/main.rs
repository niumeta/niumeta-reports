use sha3::{Digest,Sha3_256,Shake256,digest::{Update,ExtendableOutput,XofReader}};
use ml_dsa::{SigningKey,MlDsa44,MlDsa65,Seed};
use ml_kem::{DecapsulationKey,MlKem768,kem::KeyExport,FromSeed};
fn h(b:&[u8])->String{hex::encode(Sha3_256::digest(b))}
fn main(){
 let j:serde_json::Value=serde_json::from_str(&std::fs::read_to_string("xcheck.json").unwrap()).unwrap();
 let g=|k:&str|hex::decode(j[k].as_str().unwrap()).unwrap(); let e=|k:&str|j[k].as_str().unwrap().to_string();
 let sk=SigningKey::<MlDsa44>::from_seed(&Seed::try_from(&g("x44")[..]).unwrap());
 println!("pk44 {}",h(&ml_dsa::signature::Keypair::verifying_key(&sk).encode())==e("p44"));
 let s=sk.expanded_key().sign_deterministic(&g("m44"),b"NiuMeta-hybrid-v1").unwrap(); println!("sig44 {}",h(&s.encode())==e("s44"));
 let sk=SigningKey::<MlDsa65>::from_seed(&Seed::try_from(&g("r65")[..]).unwrap());
 println!("pk65 {}",h(&ml_dsa::signature::Keypair::verifying_key(&sk).encode())==e("rp65"));
 let s=sk.expanded_key().sign_deterministic(&g("mr"),b"NiuMeta-root-v1").unwrap(); println!("sig65 {}",h(&s.encode())==e("rs65"));
 let mut x=Shake256::default(); x.update(&g("xw")); let mut r=x.finalize_xof(); let mut b=[0u8;64]; r.read(&mut b);
 let dk=DecapsulationKey::<MlKem768>::from_seed(ml_kem::Seed::from(b)); println!("ek768 {}",h(&dk.encapsulation_key().to_bytes())==e("ek"));
 let k=|s:&[u8],n:usize|(s[..n].to_vec(),s[n..2*n].to_vec(),s[2*n..].to_vec());
 let (a,b1,c)=k(&g("b128"),16); let s=slh_dsa::SigningKey::<slh_dsa::Sha2_128s>::slh_keygen_internal(&a,&b1,&c); println!("slh128 后备钥 {}",hex::encode(s.as_ref().to_bytes())==e("pb128"));
 let (a,b1,c)=k(&g("h128"),16); let s=slh_dsa::SigningKey::<slh_dsa::Sha2_128s>::slh_keygen_internal(&a,&b1,&c); println!("slh128 签名钥 {}",hex::encode(s.as_ref().to_bytes())==e("ph128"));
 let z=s.try_sign_with_context(&g("mh"),b"NiuMeta-hybrid-v1",None).unwrap(); println!("slhsig128 {}",h(&z.to_bytes())==e("sh128"));
 let (a,b1,c)=k(&g("r256"),32); let s=slh_dsa::SigningKey::<slh_dsa::Sha2_256s>::slh_keygen_internal(&a,&b1,&c); println!("slh256 {}",hex::encode(s.as_ref().to_bytes())==e("rp256"));
 let z=s.try_sign_with_context(&g("mr"),b"NiuMeta-root-v1",None).unwrap(); println!("slhsig256 {}",h(&z.to_bytes())==e("rs256"));
 two_libs();
}
// SLH-DSA-SHA2-128s：slh-dsa 与 fips205 对拍；第二段读 acvp128s.jsonl（由 NIST ACVP 样例筛出，可缺）
use fips205::{slh_dsa_sha2_128s as f,traits::{SerDes,Signer,Verifier,KeyGen}};
type Sk=slh_dsa::SigningKey<slh_dsa::Sha2_128s>; type Vk=slh_dsa::VerifyingKey<slh_dsa::Sha2_128s>; type Sg=slh_dsa::Signature<slh_dsa::Sha2_128s>;
fn va(pk:&[u8],m:&[u8],c:&[u8],sg:&[u8])->bool{match(Vk::try_from(pk),Sg::try_from(sg)){(Ok(v),Ok(s))=>v.try_verify_with_context(m,c,&s).is_ok(),_=>false}}
fn vb(pk:&[u8],m:&[u8],c:&[u8],sg:&[u8])->bool{let(Ok(p),Ok(s))=(<[u8;32]>::try_from(pk),<[u8;7856]>::try_from(sg))else{return false};f::PublicKey::try_from_bytes(p).map(|p|p.verify(m,&s,c)).unwrap_or(false)}
fn two_libs(){
 let (mut ok,mut bad)=(0u32,0u32); let mut t=|n:&str,v:bool|{if v{ok+=1}else{bad+=1;println!("失败 {n}")}};
 for i in 0..8usize{let sd:Vec<u8>=(0..48).map(|j|((i*97+j*31+7)%256) as u8).collect();
  let a=Sk::slh_keygen_internal(&sd[..16],&sd[16..32],&sd[32..]); let pa=a.as_ref().to_bytes().to_vec();
  let (q,b)=f::KG::keygen_from_seed::<16>(sd[..16].try_into().unwrap(),sd[16..32].try_into().unwrap(),sd[32..].try_into().unwrap()); let pb=q.into_bytes().to_vec(); t("公钥",pa==pb);
  for c in [vec![],b"NiuMeta-hybrid-v1".to_vec(),vec![7u8;255]]{let m:Vec<u8>=(0..155).map(|j|(j*i+3) as u8).collect();
   let x=a.try_sign_with_context(&m,&c,None).unwrap().to_bytes().to_vec(); let y=b.try_sign(&m,&c,false).unwrap().to_vec();
   t("签名逐字节",x==y&&x.len()==7856); t("互验",va(&pa,&m,&c,&y)&&vb(&pa,&m,&c,&x));
   for p in [0usize,15,16,3000,7855]{let mut z=x.clone();z[p]^=1;t("改签名须拒",!va(&pa,&m,&c,&z)&&!vb(&pa,&m,&c,&z));}
   let mut m2=m.clone();m2[154]^=1;t("改消息须拒",!va(&pa,&m2,&c,&x)&&!vb(&pa,&m2,&c,&x)); t("错 ctx 须拒",!va(&pa,&m,b"x",&x)&&!vb(&pa,&m,b"x",&x));
   t("短 1 须拒",!va(&pa,&m,&c,&x[..7855])&&!vb(&pa,&m,&c,&x[..7855])); let mut l=x.clone();l.push(0);t("长 1 须拒",!va(&pa,&m,&c,&l)&&!vb(&pa,&m,&c,&l));}}
 println!("128s 双库 通过 {ok} 失败 {bad}");
 let Ok(txt)=std::fs::read_to_string("acvp128s.jsonl") else{return}; let (mut ok,mut bad)=(0u32,0u32);
 for l in txt.lines(){let j:serde_json::Value=serde_json::from_str(l).unwrap(); let g=|k:&str|hex::decode(j[k].as_str().unwrap_or("")).unwrap();
  let r=match j["k"].as_str().unwrap(){
   "kg"=>{let a=Sk::slh_keygen_internal(&g("sk"),&g("pr"),&g("ps"));let(q,_)=f::KG::keygen_from_seed::<16>(g("sk")[..].try_into().unwrap(),g("pr")[..].try_into().unwrap(),g("ps")[..].try_into().unwrap());a.as_ref().to_bytes().to_vec()==g("pk")&&q.into_bytes().to_vec()==g("pk")}
   "sigGen"=>{let a=Sk::try_from(&g("sk")[..]).unwrap();let add=g("add");let x=a.try_sign_with_context(&g("m"),&g("ctx"),if add.is_empty(){None}else{Some(&add)}).unwrap().to_bytes().to_vec();let pk=a.as_ref().to_bytes().to_vec();x==g("sig")&&va(&pk,&g("m"),&g("ctx"),&x)&&vb(&pk,&g("m"),&g("ctx"),&x)}
   _=>{let o=j["ok"].as_bool().unwrap();va(&g("pk"),&g("m"),&g("ctx"),&g("sig"))==o&&vb(&g("pk"),&g("m"),&g("ctx"),&g("sig"))==o}};
  if r{ok+=1}else{bad+=1;println!("ACVP 失败 {}",j["k"])}}
 println!("ACVP 128s 通过 {ok} 失败 {bad}");
}
