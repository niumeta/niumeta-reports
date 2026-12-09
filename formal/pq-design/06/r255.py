# ristretto255（RFC 9496）与 RFC 9497 OPRF(ristretto255, SHA-512) 基础模式的独立实现；只用于生成与核对向量。
import hashlib
p = 2**255 - 19
L = 2**252 + 27742317777372353535851937790883648493
def inv(x): return pow(x, p-2, p)
D = (-121665 * inv(121666)) % p
SQRT_M1 = pow(2, (p-1)//4, p)
def is_neg(x): return (x % p) & 1
def ct_abs(x): x %= p; return (p - x) % p if is_neg(x) else x
def sqrt_ratio_m1(u, v):
    u %= p; v %= p
    v3 = v*v*v % p; v7 = v3*v3*v % p
    r = (u*v3 % p) * pow(u*v7 % p, (p-5)//8, p) % p
    check = v * r * r % p
    correct = check == u
    flipped = check == (-u) % p
    flipped_i = check == (-u * SQRT_M1) % p
    if flipped or flipped_i: r = r * SQRT_M1 % p
    return (correct or flipped), ct_abs(r)
ONE_MINUS_D_SQ = (1 - D*D) % p
D_MINUS_ONE_SQ = (D-1)*(D-1) % p
_ok, SQRT_AD_MINUS_ONE = sqrt_ratio_m1((-D - 1) % p, 1)   # a = -1
assert _ok
_ok, INVSQRT_A_MINUS_D = sqrt_ratio_m1(1, (-1 - D) % p)
assert _ok
# RFC 9496 §4.1 的常量取值（凭记忆对照，若不符则换符号）
RFC_SQRT_AD_MINUS_ONE = 25063068953384623474111414158702152701244531502492656460079210482610430750235
RFC_INVSQRT_A_MINUS_D = 54469307008909316920995813868745141605393597292927456921205312896311721017578
if SQRT_AD_MINUS_ONE != RFC_SQRT_AD_MINUS_ONE: SQRT_AD_MINUS_ONE = (-SQRT_AD_MINUS_ONE) % p
if INVSQRT_A_MINUS_D != RFC_INVSQRT_A_MINUS_D: INVSQRT_A_MINUS_D = (-INVSQRT_A_MINUS_D) % p
CONST_MATCH = (SQRT_AD_MINUS_ONE == RFC_SQRT_AD_MINUS_ONE, INVSQRT_A_MINUS_D == RFC_INVSQRT_A_MINUS_D)
IDENT = (0, 1, 1, 0)
def add(P, Q):
    X1,Y1,Z1,T1 = P; X2,Y2,Z2,T2 = Q
    A = (Y1-X1)*(Y2-X2) % p; B = (Y1+X1)*(Y2+X2) % p
    C = 2*D*T1*T2 % p; Dd = 2*Z1*Z2 % p
    E = B-A; F = Dd-C; G = Dd+C; H = B+A
    return (E*F % p, G*H % p, F*G % p, E*H % p)
def mul(k, P):
    k %= L; R = IDENT
    while k:
        if k & 1: R = add(R, P)
        P = add(P, P); k >>= 1
    return R
def decode(b):
    assert len(b) == 32
    s = int.from_bytes(b, 'little')
    if s >= p or is_neg(s): raise ValueError('noncanonical')
    ss = s*s % p; u1 = (1 - ss) % p; u2 = (1 + ss) % p; u2s = u2*u2 % p
    v = (-(D*u1*u1) - u2s) % p
    ok, isq = sqrt_ratio_m1(1, v*u2s % p)
    den_x = isq*u2 % p; den_y = isq*den_x*v % p
    x = ct_abs(2*s*den_x); y = u1*den_y % p; t = x*y % p
    if (not ok) or is_neg(t) or y == 0: raise ValueError('invalid')
    return (x, y, 1, t)
def encode(P):
    x0,y0,z0,t0 = P
    u1 = (z0+y0)*(z0-y0) % p; u2 = x0*y0 % p
    _, isq = sqrt_ratio_m1(1, u1*u2*u2 % p)
    den1 = isq*u1 % p; den2 = isq*u2 % p; z_inv = den1*den2*t0 % p
    ix0 = x0*SQRT_M1 % p; iy0 = y0*SQRT_M1 % p
    ench = den1*INVSQRT_A_MINUS_D % p
    rot = is_neg(t0*z_inv)
    x, y, den_inv = (iy0, ix0, ench) if rot else (x0, y0, den2)
    if is_neg(x*z_inv): y = (-y) % p
    return ct_abs(den_inv*(z0 - y)).to_bytes(32, 'little')
def _map(t):
    r = SQRT_M1*t*t % p
    u = (r+1)*ONE_MINUS_D_SQ % p
    v = (-1 - r*D)*(r + D) % p
    ok, s = sqrt_ratio_m1(u, v)
    s_prime = (-ct_abs(s*t)) % p
    if not ok: s = s_prime
    c = (p-1) if ok else r
    N = (c*(r-1)*D_MINUS_ONE_SQ - v) % p
    w0 = 2*s*v % p; w1 = N*SQRT_AD_MINUS_ONE % p; w2 = (1 - s*s) % p; w3 = (1 + s*s) % p
    return (w0*w3 % p, w2*w1 % p, w1*w3 % p, w0*w2 % p)
def from_uniform(b):
    assert len(b) == 64
    t1 = int.from_bytes(b[:32], 'little') & ((1 << 255) - 1)
    t2 = int.from_bytes(b[32:], 'little') & ((1 << 255) - 1)
    return add(_map(t1 % p), _map(t2 % p))
BASE = decode(bytes.fromhex('e2f2ae0a6abc4e71a884a961c500515f58e30b6aa582dd8db6a65945e08d2d76'))
def expand_xmd_sha512(msg, dst, n):
    b = 64; ell = -(-n // b)
    dstp = dst + bytes([len(dst)])
    b0 = hashlib.sha512(b'\x00'*128 + msg + n.to_bytes(2, 'big') + b'\x00' + dstp).digest()
    bi = hashlib.sha512(b0 + b'\x01' + dstp).digest(); out = bi
    for i in range(2, ell+1):
        bi = hashlib.sha512(bytes(x ^ y for x, y in zip(b0, bi)) + bytes([i]) + dstp).digest(); out += bi
    return out[:n]
CTX = b'OPRFV1-' + b'\x00' + b'-ristretto255-SHA512'
def hash_to_group(msg): return from_uniform(expand_xmd_sha512(msg, b'HashToGroup-' + CTX, 64))
def finalize(inp, u):
    return hashlib.sha512(len(inp).to_bytes(2, 'big') + inp + (32).to_bytes(2, 'big') + u + b'Finalize').digest()
def self_test():
    assert encode(BASE).hex() == 'e2f2ae0a6abc4e71a884a961c500515f58e30b6aa582dd8db6a65945e08d2d76'
    two = encode(mul(2, BASE)).hex()
    assert two == '6a493210f7499cd17fecb510ae0cea23a110e8d5b901f8acadd3095c73a3b919', two
    assert encode(mul(L, BASE)) == bytes(32)
    # RFC 9497 附录 A.1.1（OPRF 模式，ristretto255-SHA512），向量 1
    sk = int.from_bytes(bytes.fromhex('5ebcea5ee37023ccb9fc2d2019f9d7737be85591ae8652ffa9ef0f4d37063b0e'), 'little')
    blind = int.from_bytes(bytes.fromhex('64d37aed22a27f5191de1c1d69fadb899d8862b58eb4220029e036ec4c1f6706'), 'little')
    inp = bytes.fromhex('00')
    B = mul(blind, hash_to_group(inp))
    be = encode(B).hex()
    Z = mul(sk, B); ze = encode(Z).hex()
    N = mul(pow(blind, L-2, L), Z)
    out = finalize(inp, encode(N)).hex()
    return dict(const_match=CONST_MATCH, blinded=be, evaluated=ze, output=out,
        blinded_ok = be == '609a0ae68c15a3cf6903766461307e5c8bb2f95e7e6550e1ffa2dc99e412803c',
        evaluated_ok = ze == '7ec6578ae5120958eb2db1745758ff379e77cb64fe77b0b2d8cc917ea0869c7e',
        output_ok = out == '527759c3d9366f277d8c6020418d96bb393ba2afb20ff90df23fb7708264e2f3ab9135e3bd69955851de4b1f9fe8a0973396719b7912ba9ee8aa7d0b5e24bcf6')
if __name__ == '__main__':
    import json; print(json.dumps(self_test(), indent=1))
