# 生成 Ristretto255 盲化段的见证提示。仅测试数据。
import sys, os, json
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
from r255 import *
from r255 import _map
def lim(v): v %= p; return [hex(v & (2**120-1)), hex((v >> 120) & (2**120-1)), hex(v >> 240)]
def aff(P): zi = inv(P[2]); return (P[0]*zi % p, P[1]*zi % p)
hi = lambda v: hex((v % p & (2**120-1)) >> 1)
def h_dbl(a):
    x, y = a; D_ = (y*y-x*x) % p; x3 = 2*x*y*inv(D_) % p; y3 = (x*x+y*y)*inv(2-D_) % p
    return [lim(D_), lim(x3), lim(y3)], (x3, y3)
def h_add(a, b):
    x, y = a; X, Y = b; k = D*X*Y % p; M = x*y % p; C = M*k % p
    x3 = (x*Y+y*X)*inv(1+C) % p; y3 = (y*Y+x*X)*inv(1-C) % p
    return [lim(M), lim(C), lim(x3), lim(y3)], (x3, y3)
def h_cache(a): M = a[0]*a[1] % p; return [lim(M), lim(M*D)]
def h_tbl(P):
    cur = P; adds = []; ch = []; t = [(0, 1), P]
    for _ in range(14):
        h, cur = h_add(cur, P); adds.append(h); ch.append(h_cache(cur)); t.append(cur)
    return dict(c1=h_cache(P), adds=adds, caches=ch), t
def digs(a): assert 0 <= a < 2**128; return [(a >> (4*(31-i))) & 15 for i in range(32)]
def h_mul(P, Q, a, b, check=True):
    tp, TP = h_tbl(P); tq, TQ = h_tbl(Q); A = digs(a); B = digs(b); dbls = []; adds = []
    h1, acc = h_add(TP[A[0]], TQ[B[0]]); adds.append([h1, h1])
    for i in range(1, 32):
        ds = []
        for _ in range(4): h, acc = h_dbl(acc); ds.append(h)
        dbls.append(ds); h0, acc = h_add(acc, TP[A[i]]); h1, acc = h_add(acc, TQ[B[i]]); adds.append([h0, h1])
    if check: assert acc[0]*acc[1] % p == 0
    return dict(tp=tp, tq=tq, dbls=dbls, adds=adds)
def short(r):
    # a ≡ r b (mod L)，|a|,|b| < 2^128
    r0, r1, t0, t1 = L, r % L, 0, 1
    while r1 >= 2**127: q = r0//r1; r0, r1 = r1, r0-q*r1; t0, t1 = t1, t0-q*t1
    a, b = r1, t1
    if b < 0: a, b, neg_a = a, -b, True
    else: neg_a = False
    # a = (neg? -r : r) * b；aP + b*(σB)=0 ⇒ σ = -1 当 a=rb
    assert (a - (-r if neg_a else r)*b) % L == 0 and 0 < b < 2**128
    return a, b, (not neg_a)
def h_map(t):
    r = SQRT_M1*t*t % p; u = (r+1)*ONE_MINUS_D_SQ % p; v = (-1-r*D)*(r+D) % p
    ok, s = sqrt_ratio_m1(u, v)
    if not ok: s = (-ct_abs(s*t)) % p
    c = p-1 if ok else r; cr = c*(r-1) % p; n = (cr*D_MINUS_ONE_SQ-v) % p
    w1 = n*SQRT_AD_MINUS_ONE % p; w0 = 2*s*v % p; ss = s*s % p
    x = w0*inv(w1) % p; y = (1-ss)*inv(1+ss) % p
    assert aff(_map(t)) == (x, y)
    f = lim
    return dict(ok=ok, s=f(s), s_hi=hi(s), r=f(r), rd=f(r*D), u=f(u), v=f(v), rhs=f(u if ok else r*u), ss=f(ss), cr=f(cr), n=f(n), w1=f(w1), w0=f(w0), x=f(x), y=f(y)), (x, y)
def h_h2g(b):
    ts = [int.from_bytes(b[i:i+32], 'little') & (2**255-1) for i in (0, 32)]
    m1, p1 = h_map(ts[0] % p); m2, p2 = h_map(ts[1] % p); a, P = h_add(p1, p2)
    return [b[31] & 127, b[63] & 127], dict(m1=m1, m2=m2, c=h_cache(p2), add=a, cp=h_cache(P)), P
def h_dec(b):
    s = int.from_bytes(b, 'little'); ss = s*s % p; u1 = (1-ss) % p; u2 = (1+ss) % p; v = (-(D*u1*u1)-u2*u2) % p
    ok, i = sqrt_ratio_m1(1, v*u2*u2 % p); dx = i*u2 % p; dy = i*dx*v % p; x0 = 2*s*dx % p; x = ct_abs(x0); y = u1*dy % p; t = x*y % p
    f = lim
    return dict(s_hi=hi(s), ss=f(ss), u1s=f(u1*u1), u2s=f(u2*u2), v=f(v), vu=f(v*u2*u2), i=f(i), ii=f(i*i), dx=f(dx), dxv=f(dx*v), dy=f(dy),
        x=f(x), x_hi=hi(x), xneg=(x != x0), y=f(y), t=f(t), t_hi=hi(t), k=f(t*D), du=f(D*u1*u1)), (x, y)
def neg(P): return ((-P[0]) % p, P[1])
def toml(v):
    if isinstance(v, bool): return 'true' if v else 'false'
    if isinstance(v, int): return str(v)
    if isinstance(v, str): return '"%s"' % v
    if isinstance(v, dict): return '{' + ', '.join('%s = %s' % (k, toml(x)) for k, x in v.items()) + '}'
    return '[' + ', '.join(toml(x) for x in v) + ']'
def build(uni, r, Bb, Zb, ub):
    """uni: 64 B 均匀字节；返回公共见证字典（不含 in / W）"""
    tops, hg, P = h_h2g(uni)
    dec, U = h_dec(ub)
    Bp = aff(decode(Bb)); Zp = aff(decode(Zb))
    a, b, ng = short(r)
    Bn, Zn = (neg(Bp), neg(Zp)) if ng else (Bp, Zp)
    h = [h_mul(P, Bn, a, b), h_mul(U, Zn, a, b)]
    nk = lambda Q: [lim(Q[0]), lim(D*Q[0]*Q[1])]
    return dict(b_pt=[lim(Bp[0]), lim(Bp[1])], z_pt=[lim(Zp[0]), lim(Zp[1])], u=list(ub), tops=tops, hg=hg, dec=dec,
        hb=h_cache(Bp), hz=h_cache(Zp), s=dict(a=digs(a), b=digs(b), neg=ng), nb=nk(Bn), nz=nk(Zn), mh=h)
