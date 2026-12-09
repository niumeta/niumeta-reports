#!/usr/bin/env python3
"""Appendix C.4 #45, #48 - #51 of CORE v10 and the numbers of joint review v10 (R10-L1, R10-M1, R10-M5): exact integer /
rational recomputation (single thread, no JVM).  #48 is the script printed in CORE v10 4.6.7.2a, re-run unchanged."""
from fractions import Fraction as Fr
from math import comb
def tail(n, a, b, T):                      # P[Bin(n, a/b) >= T], exact
    if T <= 0: return Fr(1)
    if T > n: return Fr(0)
    return Fr(sum(comb(n, k) * a**k * (b - a)**(n - k) for k in range(T, n + 1)), b**n)
Fs, Fs35 = tail(129, 3, 10, 80), tail(129, 7, 20, 80)
def Tmin(n, a, b, bound):
    T = max(1, n // 2 - 40)
    while tail(n, a, b, T) > bound: T += 1
    return T
def Tstar(n):
    bft = n - (n - 1) // 3
    if n > 512: return n // 2 + 1
    if n < 26: return bft
    return min(bft, max(Tmin(n, 3, 10, Fs), Tmin(n, 7, 20, Fs35), n // 2 + 1))
B = Fr(1, 10**6)
blk = {n: tail(n, 2, 5, n - Tstar(n) + 1) for n in range(4, 1025)}
bad = [n for n in blk if blk[n] > B]
print('#48 GR_LATCH_N =', max(bad) + 1, '(text 563); first n in 27..1024 with block <= 1e-6:', min(n for n in range(27, 1025) if blk[n] <= B), '(text 553)')
print('#48 n = 553..564:', ' '.join('%d:%.3e' % (n, float(blk[n])) for n in range(553, 565)))
print('#48 n = 600 / 700 / 1024: %.2e / %.2e / %.2e   (text 4.55e-7 / 5.49e-8 / 6.15e-11)' % tuple(float(blk[n]) for n in (600, 700, 1024)))
# #45: n = 1024, T* = 513; independent absence vs deterministic offline ceil(d n)
n = 1024; T = 513; need = n - T + 1
ind = [tail(n, 7, 20, need), tail(n, 2, 5, need), tail(n, 13, 30, need)]
det = [tail(n, 3, 10, need - (-(-n * 5 // 100))), tail(n, 3, 10, need - (-(-n // 10))), tail(n, 1, 3, need - (-(-n // 10)))]
print('#45 block, independent absence 35%% / 40%% / 1/3+10%%: %.2e / %.2e / %.2e  (text 5.73e-23 / 6.15e-11 / 1.04e-5)' % tuple(map(float, ind)))
print('#45 block, deterministic offline 30%%+5%% / 30%%+10%% / 1/3+10%%: %.2e / %.2e / %.2e  (text 6.13e-24 / 8.31e-12 / 5.61e-6)' % tuple(map(float, det)))
print('#45 forge 30%% / 1/3 / 40%%: %.2e / %.2e / %.2e  (text 3.16e-41 / 1.59e-28 / 4.06e-11)' % tuple(float(tail(n, a, b, T)) for a, b in ((3, 10), (1, 3), (2, 5))))
# deterministic-offline criterion gives 523 (v9 value)
g = max(k for k in range(27, 1025) if tail(k, 3, 10, k - Tstar(k) + 1 - (-(-k // 10))) > B) + 1
print('#45 same criterion under the deterministic-offline convention: n0 =', g, '(text 523)')
# #49 / R10-L1: universe 24 -> 563 with net increase max(1, ceil(N / 16)) per window
def fill(n0, target):
    N, w = n0, 0
    while N < target: N += max(1, -(-N // 16)); w += 1
    return w
print('#49 windows 24 -> 563 at max(1, ceil(N/16)) per window:', fill(24, 563), '(CORE text "about 52", joint review v10 R10-L1: 48); + GR_KEY_MIN_AGE 7 =', fill(24, 563) + 7)
# R10-M5 (a): outsiders that reach the threshold of 24 + x by themselves
x = next(x for x in range(1, 200) if x >= Tstar(24 + x))
print('R10-M5(a): smallest x with x >= T*(24 + x):', x, 'n =', 24 + x, 'T* =', Tstar(24 + x), '; windows 24 ->', 24 + x, ':', fill(24, 24 + x), '(+ 7 key age =', fill(24, 24 + x) + 7, ')')
for h in (24, 59, 100):
    x = next(x for x in range(1, 400) if x >= (h + x) - Tstar(h + x) + 1)
    print('R10-M5(b): honest universe %d: %d abstaining identities block (n = %d, T* = %d)' % (h, x, h + x, Tstar(h + x)))
# #50
print('#50 recovery: proposal at record age 2..3 d (final after T_PEND 2 d, RECOVER_PROPOSE_AGE_MAX 3 d) + 21 d = t0 + 23..24 d;',
      'Working stays 129: newest final 129 record has age <= 7 + 2 = 9 d (epoch 7 d; <= 11 d with 9-day epochs) << 25 d;',
      'expiry readyAt + 30 d => up to', (30 - 0) // 3, 'voided vetoes of 72 h each fit before expiry')
# R10-M1: candidates at readyAt and the remaining epoch age
print('R10-M1: at readyAt rec_p has age 23..24 d; final 129 records not older than it: ages', [24 - 7 * i for i in range(4)], '(the newest is final only if age >= 2) -> up to 4 candidates;',
      'remaining epoch age 26 - age:', [26 - (24 - 7 * i) for i in range(4)])
def bin_ge(n, a, b, T): return float(tail(n, a, b, T))
for (a, b) in ((1, 5), (3, 10)):
    p1 = bin_ge(129, a, b, 31)
    print('R10-M1: adversary share %d/%d: P[>= 31 of 129 seats] = %.3f, best of 4 independent epochs = %.3f' % (a, b, p1, 1 - (1 - p1)**4))
# #51 beacon
print('#51 beacon: TB_PIN_SHARE_DUE 14400 blocks = 1 window, TB_PIN_SHELVE_MAX 100800 blocks =', 100800 // 14400, 'windows; m re-rolls of one reader take >=', '7 m windows; with TB_PIN_MAX_OUTSTANDING 8 the limit does not shorten it (an abandoned pin + its successor count as one)')
