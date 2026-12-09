#!/usr/bin/env python3
"""Exact (rational) checks of the balance-witness numbers of CORE v5 4.6.1 (appendix C items 11, 24).
No JVM.  Output: ba_stats.out"""
from fractions import Fraction as Fr
from math import comb
def tail(n, p, k):            # P[Bin(n,p) >= k], exact
    q = 1 - p
    return sum(comb(n, i) * p**i * q**(n - i) for i in range(max(k, 0), n + 1))
P3 = Fr(3, 10)
FSTAR = tail(129, P3, 80)
def T(n):
    for t in range(0, n + 1):
        if tail(n, P3, t) <= FSTAR: return t
    return None
def blocked(n, t, pa, ph=Fr(2, 100)):
    # adversary seat w.p. pa abstains; honest seat unavailable w.p. ph  => a seat does not sign w.p. pa + (1-pa)*ph
    r = pa + (1 - pa) * ph
    return tail(n, r, n - t + 1)
def struct(n, t, pa):         # adversary alone holds > n - T seats of the set (sticky: same set during the overstay)
    return tail(n, pa, n - t + 1)
def f(x): return '%.3g' % float(x)
print('F* = P[Bin(129,3/10) >= 80] =', f(FSTAR))
print('\n n   T(n)  n-T  design  b(30%+2%)  design_b  struct(30%)  struct(33%)  struct(35%)  b^35<=F*  minShare=(n-T+1)/n')
design = {129: (80, '4.6%'), 125: (79, '8.3%'), 120: (76, '9.1%'), 115: (74, '14%'), 110: (72, '21%'), 105: (69, '23%'),
          100: (67, '32%'), 98: (66, '35%'), 97: (66, '40%'), 96: (65, '38%'), 95: (None, '(0.436)'), 26: (26, '-')}
for n in (129, 125, 120, 115, 110, 105, 100, 98, 97, 96, 95, 59, 26):
    t = T(n); b = blocked(n, t, P3)
    d = design.get(n, (None, ''))
    print('%4d %4d %4d  %-6s %9s  %-8s %11s %11s %11s   %-5s   %.3f' % (
        n, t, n - t, d[0] if d[0] else '', f(b), d[1], f(struct(n, t, P3)), f(struct(n, t, Fr(33, 100))),
        f(struct(n, t, Fr(35, 100))), b**35 <= FSTAR, (n - t + 1) / n))
print('\nmin n with T(n) defined (T <= n):', min(n for n in range(1, 130) if T(n) is not None))
print('min n such that b(m)^35 <= F* for all m in n..129:', next(n for n in range(26, 130) if all(blocked(m, T(m), P3)**35 <= FSTAR for m in range(n, 130))))
print('\nstandard tier n = 129, T = 80, three sets, per window:')
for pa in (Fr(20, 100), Fr(24, 100), Fr(25, 100), P3, Fr(33, 100), Fr(35, 100), Fr(40, 100), Fr(45, 100), Fr(50, 100)):
    b = blocked(129, 80, pa); s = struct(129, 80, pa); forge = tail(129, pa, 80)
    print('  adv %2d%%: forge/set %-9s blocked/set(+2%%) %-9s all3 %-9s | structural/set %-9s all3 (independent) %-9s all3 (identical sets) %-9s | design b^35: %-9s | windows to first sticky break (indep) %-9s (40 shards: %s yr)' % (
        int(pa * 100), f(forge), f(b), f(b**3), f(s), f(s**3), f(s), f((b**3)**35), f(1 / s**3) if s else 'inf', f(1 / s**3 / 40 / 365) if s else 'inf'))
print('\nWorking lever for comparison: fraction of time the adversary holds >= 31 of 129 Working seats (can refuse to vote):')
for pa in (Fr(20, 100), Fr(24, 100), Fr(25, 100), P3):
    print('  adv %2d%%: %s' % (int(pa * 100), f(tail(129, pa, 31))))
