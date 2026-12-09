#!/usr/bin/env python3
"""Exact checks of the v7 cold-start numbers (CORE v7 4.6.1, 4.6.6 sections 3 / 5; appendix C.5 #29 - #31, C.7 #42 / #43 arithmetic,
probes P-5 / P-6).  Single-threaded, no JVM.  Output: ba_stats7.out"""
from fractions import Fraction as Fr
from math import comb, ceil
import random
def tails(n, p):
    num, den = p.numerator, p.denominator; q = den - num
    t = [0] * (n + 2)
    for k in range(n, -1, -1): t[k] = t[k + 1] + comb(n, k) * num ** k * q ** (n - k)
    return t, den ** n
def P(n, p, k):
    if k <= 0: return Fr(1)
    if k > n: return Fr(0)
    t, D = tails(n, p); return Fr(t[k], D)
def f(x): return '%.1e' % float(x)
P30, P35, P33 = Fr(3, 10), Fr(7, 20), Fr(1, 3)
FS30 = P(129, P30, 80); FS35 = P(129, P35, 80)
T = {}
for n in range(4, 513):
    a, D = tails(n, P30); b, E = tails(n, P35)
    t30 = next((t for t in range(n + 2) if Fr(a[t], D) <= FS30)); t35 = next((t for t in range(n + 2) if Fr(b[t], E) <= FS35))
    t = max(t30, t35, n // 2 + 1); T[n] = t if t <= n else None
BFT = {n: n - (n - 1) // 3 for n in range(4, 513)}
TS = {n: BFT[n] if T[n] is None else min(BFT[n], T[n]) for n in range(4, 513)}
print('== T*(n) = min(T_BFT(n), T(n)), n = 4 .. 512 ==')
print('smallest n with T(n) defined:', min(n for n in T if T[n] is not None), '(text: 26)')
print('T* monotone non-decreasing:', all(TS[n] <= TS[n + 1] for n in range(4, 512)))
print('T* >= floor(n/2) + 1 for all n:', all(TS[n] >= n // 2 + 1 for n in range(4, 513)))
print('n <= 97 => T* = T_BFT:', all(TS[n] == BFT[n] for n in range(4, 98)), '; n >= 98 => T* = T(n):', all(TS[n] == T[n] for n in range(98, 513)))
print('n in 26..512 with T(n) > T_BFT(n):', 'all of 26..95 and ' + str([n for n in range(96, 513) if T[n] > BFT[n]]) if all(T[n] > BFT[n] for n in range(26, 96)) else [n for n in range(26, 513) if T[n] > BFT[n]])
print('n with T(n) = T_BFT(n):', [n for n in range(26, 513) if T[n] == BFT[n]], '(text: 96 equal, 97 the only later point with T > T_BFT)')
print('T*(n) / blocking number n - T* + 1, n = 4 .. 40:')
print('  ' + '  '.join('%d:%d/%d' % (n, TS[n], n - TS[n] + 1) for n in range(4, 41)))
print('spot values (text: T*(20) = 14, T*(47) = 32, T*(100) = 67, T*(129) = 80, T*(232) = 128, T*(262) = 141):',
      {n: TS[n] for n in (10, 15, 20, 40, 47, 100, 129, 232, 262)})
print('\n== C.7 #42 / #43 deterministic bounds, n = 4 .. 40 ==')
print('adversary + offline <= n - T* => witness reachable (honest online >= T*):', all((n - x) >= TS[n] for n in range(4, 41) for x in range(0, n - TS[n] + 1)))
print('adversary < T* => no forged witness; any two witnesses share >= 2T* - n >= 1 seats: min 2T* - n =', min(2 * TS[n] - n for n in range(4, 513)))
print('n in 4..40 where floor(0.3 n) adversaries can block alone (>= n - T* + 1):', [n for n in range(4, 41) if (3 * n) // 10 >= n - TS[n] + 1] or 'none')
draft = {n: max(ceil(Fr(2 * n, 3)) + 1, BFT[n]) for n in range(4, 513)}
print('   with the first-draft formula max(ceil(2n/3) + 1, T_BFT):', [n for n in range(4, 41) if (3 * n) // 10 >= n - draft[n] + 1])
print('   with T = floor(n/2): two disjoint quorums exist (2T <= n) for every n; forging needs only', {n: n // 2 for n in (10, 20, 40)})
print('\n== section 3.4 table (binomial; forge = P[adv >= T], block = P[adv >= n - T + 1]) ==')
print('  n  formula   T  blk#  forge30  block30  forge1/3 block1/3')
for n in (7, 13, 20, 40, 129, 232, 262):
    for nm, tt in (('draft', draft[n]), ('T*', TS[n])):
        if n >= 129 and nm == 'draft': tt = BFT[n]
        print('%4d %-6s %4d %4d   %-8s %-8s %-8s %-8s' % (n, nm if n < 129 or nm == 'T*' else 'BFT', tt, n - tt + 1, f(P(n, P30, tt)), f(P(n, P30, n - tt + 1)), f(P(n, P33, tt)), f(P(n, P33, n - tt + 1))))
print('\n== C.5 #30 BA_GRAD_N: smallest n such that for all m in n..512, P[Bin(m, 0.3) >= m - T*(m) + 1 - ceil(x m)] <= 1e-6 ==')
for x in (Fr(0), Fr(2, 100), Fr(5, 100)):
    okm = {m: P(m, P30, m - TS[m] + 1 - ceil(x * m)) <= Fr(1, 10**6) for m in range(26, 513)}
    n0 = next((n for n in range(26, 513) if all(okm[m] for m in range(n, 513))), None)
    print('  x = %4.0f%%: %s' % (float(x) * 100, n0), '   (text: 2% => 262, 5% => 314)' if x else '   (v6 BA_OPEN_N_MIN: 232)')
print('\n== section 5.2: Q / D / I / S (USDC) ==')
QF, QC, BQN = 10**13, 5 * 10**13, 232
def Q(n): return max(QF, QC * min(n, BQN) // BQN) if n >= 10 else QC * n // BQN
for n in (4, 9, 10, 15, 20, 40, 46, 47, 100, 129, 232, 262):
    q = Q(n); d = q // 10
    print('  n-hat %3d  T* %3d  Q %.3f M  D %.3f M  I %.3f M  S %.3f M' % (n, TS[n], q / 1e12, d / 1e12, 2 * d / 1e12, d // 5 / 1e12))
print('  first n-hat above the floor:', next(n for n in range(10, 233) if Q(n) > QF), ' step per expert above it: %.4f M' % (QC / BQN / 1e12))
print('\n== C.5 #29: R(d) = min(100 000 + 5 000 (d - 1), 1 000 000) from the first deposit ==')
def days(total):
    s, d = 0, 0
    while s < total: d += 1; s += min(100000 + 5000 * (d - 1), 1000000)
    return d
print('  day R reaches 1 M:', next(d for d in range(1, 400) if 100000 + 5000 * (d - 1) >= 1000000), '(text: 181)')
for tot in (10**7, 5 * 10**7):
    print('  %d M paid out after %d days (text: %s); malicious hot swap: + 21 d time lock + 14 d = day %d after queueing (text for 50 M: about 159)' % (tot // 10**6, days(tot), '47' if tot == 10**7 else '124', days(tot) + 35))
print('\n== P-5: witness formation, n in 4..40, foundation share 50 - 90 %, foundation seats offline 0 - 5 ==')
for ext in ('all external seats sign', 'no external seat signs'):
    tot = ok = 0; worst = {}
    for n in range(4, 41):
        for sh in (50, 60, 70, 80, 90):
            nF = (n * sh + 99) // 100
            for off in range(0, 6):
                if off > nF: continue
                signers = (nF - off) + ((n - nF) if ext.startswith('all') else 0)
                tot += 1; good = signers >= TS[n]; ok += good
                if not good: worst[off] = worst.get(off, 0) + 1
    print('  %-24s formed in %d / %d cells (%.1f %%); failures by offline count: %s' % (ext, ok, tot, 100.0 * ok / tot, dict(sorted(worst.items()))))
print('  foundation offline seats tolerated with all externals signing = n - T*: ', {n: n - TS[n] for n in (4, 7, 10, 13, 15, 20, 30, 40)})
print('  n = 20, n_F = 15: F_CAN_SIGN', 15 >= TS[20], ' F_CAN_BLOCK', 15 >= 20 - TS[20] + 1, ' EXT_CAN_SIGN', 5 >= TS[20], '; 7 foundation seats offline => signers', 13, '< T* = 14')
print('\n== P-6: n-hat = min of the last 7 installed n under churn of +-2 per window (uniform step in -2..2 inside a band; 200 000 windows, seed 7) ==')
print('  band        deposits closed (n-hat < 10)   open/close flips per 100 windows   Q above the floor   mean Q')
for lo, hi in ((6, 10), (8, 12), (9, 13), (10, 14), (12, 16), (43, 47), (45, 49), (46, 50), (47, 51), (49, 53)):
    random.seed(7); W = 200000; n = (lo + hi) // 2; ring = [n] * 7; closed = above = flips = 0; prevc = n < 10; qs = 0
    for _ in range(W):
        n = min(hi, max(lo, n + random.randint(-2, 2))); ring = ring[1:] + [n]; nh = min(ring)
        c = nh < 10; closed += c; flips += (c != prevc); prevc = c; above += Q(nh) > QF; qs += Q(nh)
    print('  n in [%2d, %2d]   %5.1f %%                         %5.2f                              %5.1f %%            %.3f M' % (lo, hi, 100.0 * closed / W, 100.0 * flips / W, 100.0 * above / W, qs / W / 1e12))
print('  (uniform churn inside a band is an illustration, not a forecast: the seven-window minimum makes the gate follow the LOW edge of the band)')
print('\n== C.1 #2 / K-2 (c) arithmetic at D1 size (n 129, T_stop 44, majority 65) ==')
for A, HS in ((64, 44), (44, 44), (0, 44), (0, 64)):
    need = max(65, HS + 1) - A; avail = 129 - A - HS
    print('  A = %2d, honest signers %2d: void needs %2d honest signatures from outside the set (%d honest seats outside); available by RESUME-1 whenever the reason reads false: %s' % (A, HS, max(need, 0), avail, avail >= need))
