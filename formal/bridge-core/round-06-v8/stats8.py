#!/usr/bin/env python3
"""Round 6: exact integer checks of the numbers newly computed in ES-D11-CORE v8 (appendix C.4 #42 - #46). No JVM."""
from fractions import Fraction as F
print('== C.4 #42: REPIN_STATE_AGE_MAX, proposal limit, slack per proposal day ==')
AGE = 3369600; TL = 21 * 86400
print('REPIN_STATE_AGE_MAX = %d s = %s d; proposal limit = %s d' % (AGE, F(AGE, 86400), F(AGE - TL, 86400)))
for a in (0, 2, 7, 9, 14, 16, 17, 18):
    lo, hi = a + 21, min(a + 30, 39)
    print('  proposal at age %2d d: execution window [%d, %d] d, slack %d d, tolerated voided vetoes (72 h + 1 h / + 1 d): %d / %d'
          % (a, lo, hi, hi - lo, int(F(hi - lo) / (3 + F(1, 24))), (hi - lo) // 4))
print('  first maturity after a re-pin ~ proposal + 23 d (round 5 P-3): old state age <= 18 + 23 = 41 d < 43 d')
print('== C.4 #43: RESUME-3 hard limit min(11 h, 42 h / S) ==')
print('  ' + '  '.join('S=%d: %s h' % (s, round(float(min(F(11), F(42, s))), 3)) for s in (1, 2, 3, 4, 5, 6, 7, 8, 10, 12, 20, 30, 40)))
print('  supply 2S / 7 per day x limit < 1  <=>  limit < 84 / S h; ratio (limit x supply):',
      '  '.join('S=%d: %.3f' % (s, float(min(F(11), F(42, s)) * F(2 * s, 7 * 24))) for s in (1, 3, 4, 12, 40)))
print('== C.4 #44: earliest doubling of the 50 M ceiling under full capture ==')
print('  ADD 21 d (public) || registry swap 21 d -> liftBoot at day 21 -> proposeCap x2 after 7 d = day 28')
print('== C.4 #45: ignition period ==')
R = lambda d: min(100000 + 5000 * (d - 1), 1000000)
Q = 10000000; D = Q // 10; S = D // 5
print('  R(21) = %d; first day with R(d) >= S (= %d): d = %d' % (R(21), S, min(d for d in range(1, 400) if R(d) >= S)))
print('  sum_{d=1..15} R(d) = %d; sealed per window 2D = %d vs paid on day 1 R(1) = %d: backlog ratio %d : 1' % (sum(R(d) for d in range(1, 16)), 2 * D, R(1), 2 * D // R(1)))
for tot in (10000000, 50000000):
    c = 0; d = 0
    while c < tot: d += 1; c += R(d)
    print('  %d M paid out in %d days' % (tot // 1000000, d))
print('== C.4 #46: D1 window thresholds (T_act, T_stop, maj) and the classes ==')
def thr(n): return (n - (n - 1) // 3, n // 3 + 1, n // 2 + 1)
for n in (7, 9, 10, 12, 13, 20, 40, 128):
    ta, ts, mj = thr(n)
    h = (0, n - ta); b = (n - ta + 1, ts - 1); m = (ts, (n - 1) // 2); tie = n // 2 if n % 2 == 0 else None
    M = ((n + 1) // 2 if n % 2 else n // 2 + 1, ta - 1)
    print('  n=%3d: %d / %d / %d   h 0..%d  b %s  m(strict, 2a<n) %d..%d  tie a=n/2: %s  M %d..%d  A >=%d   honest brake up to a <= %d'
          % (n, ta, ts, mj, h[1], ('%d..%d' % b) if b[0] <= b[1] else '-', m[0], m[1], tie if tie else '-', M[0], M[1], ta, n - ts))
print('  D1 129: 99 / 44 / 65   h 0..30  b 31..43  m 44..64  M 65..98  A >=99   honest brake up to a <= 85')
print('== I-49 boundary (attacker-only withdrawals end a mixed-quorum stop  <=>  hs < T_stop and A > hs) ==')
for n, ts in ((129, 44), (128, 43), (10, 4), (21, 8)):
    print('  n=%d T_stop=%d: hs = T_stop - 1 = %d is protected against A <= %d; hs = ceil(T_stop / 2) = %d against A <= %d'
          % (n, ts, ts - 1, ts - 1, (ts + 1) // 2, (ts + 1) // 2))
