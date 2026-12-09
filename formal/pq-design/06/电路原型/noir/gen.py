# 用法: gen.py <bs1|bs2> <输出目录> [vec 序号|rfc] [--bad KIND]
import sys, json, os, blake3
from hints25519 import *
here = os.path.dirname(os.path.abspath(__file__))
CTX = 'blind-proto output v1'
suite, out, which = sys.argv[1:4]
bad = sys.argv[5] if len(sys.argv) > 5 else None
V = json.load(open(os.path.join(here, '..', 'vectors.json')))['function']
if which == 'rfc':
    inp = b'\0'; r = int.from_bytes(bytes.fromhex('64d37aed22a27f5191de1c1d69fadb899d8862b58eb4220029e036ec4c1f6706'), 'little')
    sk = int.from_bytes(bytes.fromhex('5ebcea5ee37023ccb9fc2d2019f9d7737be85591ae8652ffa9ef0f4d37063b0e'), 'little')
else:
    v = V[int(which)]; inp = bytes.fromhex(v['input_hex']); r = int.from_bytes(bytes.fromhex(v['r']), 'little'); sk = 0x1234567 ** 8 % L
if suite == 'bs2': uni = expand_xmd_sha512(inp, b'HashToGroup-OPRFV1-\0-ristretto255-SHA512', 64)
else: uni = blake3.blake3(inp).digest(length=64)
P = from_uniform(uni)
B = encode(mul(r, P))
if suite == 'bs2' and which != 'rfc':
    Z = bytes.fromhex(v['Z']); u = bytes.fromhex(v['u'])
    assert B.hex() == v['B'] and encode(P).hex() == v['P'] and encode(mul(r, decode(u))) == Z
else:
    Z = encode(mul(sk, decode(B))); u = encode(mul(pow(r, -1, L), decode(Z)))
W = finalize(inp, u) if suite == 'bs2' else blake3.blake3(inp+u, derive_key_context=CTX).digest()
if suite == 'bs2' and which != 'rfc': assert W.hex() == v['W']
if which == 'rfc' and suite == 'bs2': assert W.hex().startswith('527759c3d9366f27') and B.hex().startswith('609a0ae68c15a3cf')
d = build(uni, r, B, Z, u)
d = dict(inp=list(inp), w=list(W), **d)
if bad == 'W': d['w'][0] ^= 1
if bad == 'inp': d['inp'][-1] ^= 1
if bad == 'scalar': d['s']['a'][31] ^= 1
if bad == 'sign': d['s']['neg'] = not d['s']['neg']
if bad == 'mulhint': d['mh'][1]['dbls'][7][2][1] = lim(int(d['mh'][1]['dbls'][7][2][1][0], 16)+1)
if bad == 'ellig': d['hg']['m1']['ok'] = not d['hg']['m1']['ok']
if bad == 'u': d['u'][3] ^= 1
if bad == 'B':   # 公开 B 换成另一个合法群元素
    Q = aff(decode(encode(mul(r+1, P)))); d['b_pt'] = [lim(Q[0]), lim(Q[1])]; d['hb'] = h_cache(Q)
    a, b, ng = short(r); Qn = neg(Q) if ng else Q
    d['nb'] = [lim(Qn[0]), lim(D*Qn[0]*Qn[1])]; d['mh'][0] = h_mul(aff(P), Qn, a, b, check=False)
if bad == 'otherx':  # 换一个 x 但保留 B：哈希到群段一致、标量段自洽地重算提示
    uni2 = bytes(64-len(b'zz'))+b'zz'; t, hg, P2 = h_h2g(uni2); d['tops'] = t; d['hg'] = hg
open(os.path.join(out, 'Prover.toml'), 'w').write('\n'.join('%s = %s' % (k, toml(x)) for k, x in d.items())+'\n')
