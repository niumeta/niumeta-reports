# 分项电路（只用于计数）
import os
imp='use lib25519::{blake3, L, H2GH, DecH, ScH, MulH, Cached, from_uniform, decode, blind_pair, public_pt, expand_sha512, finalize_sha512};\n'
S={
'seg_hash1':'fn main(i: [u8; 37]) -> pub [u8; 64] { blake3::xof64(i) }',
'seg_hash2':'fn main(i: [u8; 37]) -> pub [u8; 64] { expand_sha512(i) }',
'seg_map':'fn main(b: [u8; 64], t: [u8; 2], h: H2GH) { let _ = from_uniform(b, t, h); }',
'seg_dec':'fn main(b: [u8; 32], h: DecH) { let _ = decode(b, h); }',
'seg_mul':'fn main(c: [[L; 2]; 4], h: [[L; 2]; 4], s: ScH, nb: [L; 2], nz: [L; 2], mh: [MulH; 2]) { blind_pair(public_pt(c[0], h[0]), public_pt(c[1], h[1]), public_pt(c[2], h[2]), public_pt(c[3], h[3]), s, nb, nz, mh); }',
'seg_out1':'fn main(t: [u8; 69]) -> pub [u8; 32] { blake3::derive2(blake3::CTXKEY, t) }',
'seg_out2':'fn main(i: [u8; 37], u: [u8; 32]) -> pub [u8; 64] { finalize_sha512(i, u) }',
}
for n,b in S.items():
    os.makedirs('seg/'+n+'/src',exist_ok=True); open('seg/'+n+'/src/main.nr','w').write(imp+b+'\n')
    open('seg/'+n+'/Nargo.toml','w').write('[package]\nname = "%s"\ntype = "bin"\nauthors = [""]\n[dependencies]\nlib25519 = { path = "../../lib25519" }\n'%n)
