#!/usr/bin/env python3
"""金丝雀无私钥点：RFC 9380 hash_to_curve 的最小实现。用法：nums.py [rfc9380.txt]（给出 RFC 文本时先跑附录 J 向量）。
3-同源与 11-同源系数从 RFC 9380 附录 E 文本解析，不手抄。"""
import hashlib, re, sys
RFC = open(sys.argv[1]).read() if len(sys.argv) > 1 else None
def xmd(H, msg, dst, n):
    b, r = H().digest_size, H().block_size
    ell = -(-n // b); dp = dst + bytes([len(dst)]); assert len(dst) < 256 and ell < 256
    b0 = H(bytes(r) + msg + n.to_bytes(2, 'big') + b'\0' + dp).digest()
    bi = H(b0 + b'\1' + dp).digest(); out = bi
    for i in range(2, ell + 1):
        bi = H(bytes(x ^ y for x, y in zip(b0, bi)) + bytes([i]) + dp).digest(); out += bi
    return out[:n]
def h2f(H, msg, dst, p, L, m=2):
    u = xmd(H, msg, dst, m * L); return [int.from_bytes(u[i*L:(i+1)*L], 'big') % p for i in range(m)]
def sqrt(a, p):
    if p % 4 == 3: r = pow(a, (p + 1) // 4, p)
    else:  # p = 5 mod 8
        r = pow(a, (p + 3) // 8, p)
        if r * r % p != a % p: r = r * pow(2, (p - 1) // 4, p) % p
    return r if r * r % p == a % p else None
inv = lambda x, p: pow(x, p - 2, p)
def wadd(P, Q, a, p):
    if P is None: return Q
    if Q is None: return P
    if P[0] == Q[0]:
        if (P[1] + Q[1]) % p == 0: return None
        l = (3 * P[0] * P[0] + a) * inv(2 * P[1], p) % p
    else: l = (Q[1] - P[1]) * inv(Q[0] - P[0], p) % p
    x = (l * l - P[0] - Q[0]) % p; return x, (l * (P[0] - x) - P[1]) % p
def smul(k, P, add):
    R = None
    while k:
        if k & 1: R = add(R, P)
        P = add(P, P); k >>= 1
    return R
def sswu(u, A, B, Z, p):
    t = (Z * Z * pow(u, 4, p) + Z * u * u) % p
    x = (-B * inv(A, p) * (1 + inv(t, p))) % p if t else B * inv(Z * A, p) % p
    g = lambda x: (x * x * x + A * x + B) % p
    y = sqrt(g(x), p)
    if y is None: x = Z * u * u * x % p; y = sqrt(g(x), p)
    return (x, y) if y & 1 == u & 1 else (x, p - y)
def coeffs(title):
    sec = RFC.split(title)[-1]; sec = re.split(r'\n[A-Z]\.\d+\.  ', sec)[0]
    sec = re.sub(r'\n\nFaz.*?\n.*?\n', '\n', sec); d = {}
    for m in re.finditer(r'\*\s+k_\((\d+),(\d+)\)\s*=\s*(0x(?:[0-9a-f]+\s*)+)', sec): d[int(m[1]), int(m[2])] = int(re.sub(r'\s', '', m[3]), 16)
    return [[d[i, j] for j in sorted(b for a, b in d if a == i)] for i in (1, 2, 3, 4)]
def iso(P, k, p):
    ev = lambda c, monic=0: sum(v * pow(P[0], i, p) for i, v in enumerate(c + ([1] if monic else []))) % p
    return ev(k[0]) * inv(ev(k[1], 1), p) % p, P[1] * ev(k[2]) * inv(ev(k[3], 1), p) % p
p256 = 2**256 - 2**224 + 2**192 + 2**96 - 1; b256 = 0x5ac635d8aa3a93e7b3ebbd55769886bc651d06b0cc53b0f63bce3c3e27d2604b
pk1 = 2**256 - 2**32 - 977
pb = 0x1a0111ea397fe69a4b1ba7b6434bacd764774b84f38512bf6730d2a0f6b0f6241eabfffeb153ffffb9feffffffffaaab
p25 = 2**255 - 19; d25 = -121665 * inv(121666, p25) % p25
def eadd(P, Q):
    if P is None: return Q
    if Q is None: return P
    (a, b), (c, d) = P, Q; k = d25 * a * b * c * d % p25
    return (a * d + b * c) * inv(1 + k, p25) % p25, (b * d + a * c) * inv(1 - k, p25) % p25
def ell2(u):
    p, J = p25, 486662; x1 = -J * inv(1 + 2 * u * u, p) % p
    if x1 == 0: x1 = -J % p
    g = lambda x: (x * x * x + J * x * x + x) % p
    y = sqrt(g(x1), p)
    if y is not None: s = x1; t = y if y & 1 else p - y          # e2 = is_square(gx1) -> sgn0(y) = 1
    else: s = (-x1 - J) % p; y = sqrt(g(s), p); t = y if y & 1 == 0 else p - y
    c = sqrt(-486664 % p, p); c = c if c & 1 == 0 else p - c
    if t == 0 or (s + 1) % p == 0: return 0, 1
    return c * s * inv(t, p) % p, (s - 1) * inv(s + 1, p) % p
S2, S5 = hashlib.sha256, hashlib.sha512
def h_p256(m, d):
    q = [sswu(u, -3 % p256, b256, -10 % p256, p256) for u in h2f(S2, m, d, p256, 48)]; return wadd(*q, -3, p256)
def h_k1(m, d):
    A = 0x3f8731abdd661adca08a5558f0f5d272e953d363cb6f0e5d405447c01a444533; k = coeffs('3-Isogeny Map for secp256k1')
    q = [iso(sswu(u, A, 1771, -11 % pk1, pk1), k, pk1) for u in h2f(S2, m, d, pk1, 48)]; return wadd(*q, 0, pk1)
def h_g1(m, d):
    A = 0x144698a3b8e9433d693a02c96d4982b0ea985383ee66a8d8e8981aefd881ac98936f8da0e0f97f5cf428082d584c1d
    B = 0x12e2908d11688030018b12e8753eee3b2016c1f0f24f4070a0b9c14fcef35ef55a23215a316ceaa5d1cc48e98e172be0
    k = coeffs('11-Isogeny Map for BLS12-381 G1')
    q = [iso(sswu(u, A, B, 11, pb), k, pb) for u in h2f(S2, m, d, pb, 64)]
    ad = lambda P, Q: wadd(P, Q, 0, pb); return smul(0xd201000000010001, ad(*q), ad)
def h_ed(m, d): return smul(8, eadd(*[ell2(u) for u in h2f(S5, m, d, p25, 48)]), eadd)
SU = [(1, 'edwards25519_XMD:SHA-512_ELL2_RO_', h_ed), (2, 'P256_XMD:SHA-256_SSWU_RO_', h_p256),
      (3, 'secp256k1_XMD:SHA-256_SSWU_RO_', h_k1), (4, 'BLS12381G1_XMD:SHA-256_SSWU_RO_', h_g1)]
def enc(i, P):
    x, y = P
    if i == 1: return (y | (x & 1) << 255).to_bytes(32, 'little')
    if i < 4: return bytes([2 + (y & 1)]) + x.to_bytes(32, 'big')
    return (x | 1 << 383 | (1 << 381 if y > (pb - 1) // 2 else 0)).to_bytes(48, 'big')
def rfcvec(suite, f):
    sec = RFC.split('suite   = ' + suite + '\n')[1].split('suite   =')[0]; sec = re.sub(r'\n\nFaz-Hern.*?\n+.*?Informational.*?\n', '\n', sec); n = 0
    for blk in re.split(r'\n   msg     =', sec)[1:]:
        msg = re.sub(r'\s', '', blk.split('P.x')[0]).encode()
        g = lambda k: int(re.sub(r'\s', '', re.search(r'P\.' + k + r'\s+= ((?:[0-9a-f]+\s+)+)', blk)[1]), 16)
        assert f(msg, b'QUUX-V01-CS02-with-' + suite.encode()) == (g('x'), g('y')), (suite, msg[:9]); n += 1
    return n
MSG = b'NiuMeta_Canary_Point_v1'
L = {1: (2**252 + 27742317777372353535851937790883648493, eadd), 2: (0xffffffff00000000ffffffffffffffffbce6faada7179e84f3b9cac2fc632551, lambda a, b: wadd(a, b, -3, p256)),
     3: (0xfffffffffffffffffffffffffffffffebaaedce6af48a03bbfd25e8cd0364141, lambda a, b: wadd(a, b, 0, pk1)), 4: (0x73eda753299d7d483339d80809a1d80553bda402fffe5bfeffffffff00000001, lambda a, b: wadd(a, b, 0, pb))}
def points(): return {i: enc(i, f(MSG, b'NiuMeta_Canary_v1_' + s.encode())) for i, s, f in SU}
if __name__ == '__main__':
    for i, s, f in SU:
        print(s, 'RFC 向量通过', rfcvec(s, f)); d = b'NiuMeta_Canary_v1_' + s.encode(); P = f(MSG, d)
        o = smul(L[i][0], P, L[i][1]); assert o in (None, (0, 1)), '阶'
        print('  DST', d.decode(), len(d)); print('  x', hex(P[0])); print('  y', hex(P[1])); print('  pk', enc(i, P).hex())
