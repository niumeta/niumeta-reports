# 读 bjjp 的输出，用独立的 Python 曲线算术核对标量乘，再写 bs3bjj/Prover.toml
import json, re, sys, subprocess
q = 21888242871839275222246405745257275088548364400416034343698204186575808495617
l = 2736030358979909402780800718157159386076813972158567259200215660948447373041
V = json.load(open('../vectors.json'))['function'][0]; inp = list(bytes.fromhex(V['input_hex']))
r = int.from_bytes(bytes.fromhex(V['r']), 'little') % l; s8 = pow(7, 99, l)
open('bjjp/Prover.toml', 'w').write('inp = %s\nr = "%d"\ns8 = "%d"\n' % (inp, r, s8))
o = subprocess.run(['nargo', 'execute', '--program-dir', 'bjjp'], capture_output=True, text=True); t = o.stdout+o.stderr
m = t[t.index('output'):]; f = [int(x, 0) for x in re.findall(r'-?0x[0-9a-f]+|-?\d+', m[m.index('['):m.index(']')])]; f = [x % q for x in f]; assert len(f) == 9, t
a, d = 168700, 168696
def add(P, Q):
    x, y = P; X, Y = Q; c = d*x*X*y*Y % q
    return ((x*Y+y*X)*pow(1+c, -1, q) % q, (y*Y-a*x*X)*pow(1-c, -1, q) % q)
def mul(k, P):
    R = (0, 1)
    while k:
        if k & 1: R = add(R, P)
        P = add(P, P); k >>= 1
    return R
P, Vv, B, Z = [(f[i], f[i+1]) for i in (0, 2, 4, 6)]
assert (a*P[0]**2+P[1]**2-1-d*P[0]**2*P[1]**2) % q == 0 and mul(l, P) == (0, 1)
assert mul(s8, P) == Vv and mul(r, P) == B and mul(r, mul(8, Vv)) == Z
print('python cross-check ok')
open('bs3bjj/Prover.toml', 'w').write('inp = %s\nw = "%d"\nb = ["%d","%d"]\nz = ["%d","%d"]\nr = "%d"\nv = ["%d","%d"]\n' % (inp, f[8], *B, *Z, r, *Vv))
