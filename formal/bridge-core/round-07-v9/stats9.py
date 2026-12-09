#!/usr/bin/env python3
"""Appendix C.4 #42 - #47 of CORE v9: exact integer / rational recomputation (single thread, no JVM)."""
from fractions import Fraction as Fr
from math import comb, ceil
def tail(n, p, T):            # P[Bin(n, p) >= T], exact
    q = 1 - p; return sum(Fr(comb(n, k)) * p**k * q**(n - k) for k in range(T, n + 1))
print('#42', ceil(6 * 30.4375), ceil(36 * 30.4375), 1096 * 14400, 15782400 * 6, '(expect 183 1096 15782400 94694400);  94694400 s =', Fr(94694400, 86400), 'd')
print('#43 recovery: propose age <= 3 d, + 21 d lock = 24 d <= RECOVER_EXEC_AGE_MAX 25 d =', 2160000 / 86400, 'd = CRV_MAX_AGE 26 d - 1 d;',
      'final after T_PEND 2 d => proposal window = days 2..3 of the record, execution margin =', 25 - (3 + 21), '..', 25 - (2 + 21), 'd; rotation margin after it =', 26 - 25, '..', 26 - 23, 'd')
print('#44 re-pin: 16 + 21 =', 16 + 21, '<= 39, margin', 39 - 37, 'd; 1382400 s =', 1382400 / 86400, 'd; v8 18 + 21 =', 18 + 21, 'margin', 39 - 39)
print('#47 EV-G: 33 + 8 =', 33 + 8, '< 43')
P30, P35 = Fr(3, 10), Fr(7, 20)
Fs, Fs35 = tail(129, P30, 80), tail(129, P35, 80)
print('F* = %.3e  F*35 = %.3e' % (float(Fs), float(Fs35)))
def Tmin(n, p, bound, lo):    # min T with tail <= bound, searched upward from lo (tail is decreasing in T)
    T = lo
    while tail(n, p, T) > bound: T += 1
    return T
# #46: for n in 408..512 the table value T(n) = max(T30, T35, floor(n/2)+1) equals floor(n/2)+1; and for 513..1024 the
# binomial terms stay <= floor(n/2)+1 (so "n > 512: floor(n/2)+1" continues the same formula)
bad = []; first = None
for n in range(380, 513):
    m = n // 2 + 1
    ok = tail(n, P30, m) <= Fs and tail(n, P35, m) <= Fs35
    if ok and first is None: first = n
    if not ok: first = None
    if n >= 408 and not ok: bad.append(n)
print('#46 T(n) = floor(n/2)+1 for every n in 408..512:', not bad, bad[:5], '; holds from n =', first, 'on (within 380..512)')
bad2 = [n for n in list(range(513, 1025, 7)) + [1024] if not (tail(n, P30, n // 2 + 1) <= Fs and tail(n, P35, n // 2 + 1) <= Fs35)]
print('#46 n in 513..1024 (every 7th and 1024): binomial terms <= floor(n/2)+1:', not bad2, bad2[:5])
# #45 (part): guardian recheck layer, n = 1024, T* = 513
n = 1024; T = n // 2 + 1
print('#45 forge n=1024: 30%% %.2e  1/3 %.2e  40%% %.2e   (text: 3.2e-41 / 1.6e-28 / 4.1e-11)' % tuple(float(tail(n, p, T)) for p in (Fr(3, 10), Fr(1, 3), Fr(2, 5))))
blk = n - T + 1
print('#45 block n=1024 (>= %d absent): 35%% %.2e  40%% %.2e  1/3+10%% %.2e   (text: 6.1e-24 / 8.3e-12 / 5.6e-6)' % ((blk,) + tuple(float(tail(n, p, blk)) for p in (Fr(7, 20), Fr(2, 5), Fr(13, 30)))))
def Ts(n): return (n // 2 + 1) if n > 512 else None
g = None
for n in range(513, 700):
    if tail(n, Fr(2, 5), n - (n // 2 + 1) + 1) <= Fr(1, 10**6): g = n; break
print('#45 smallest n > 512 with P[block | 40%%] <= 1e-6:', g, '(text GR_GRAD_N = 523);',
      'n = 522: %.3e  523: %.3e  524: %.3e' % tuple(float(tail(k, Fr(2, 5), k - (k // 2 + 1) + 1)) for k in (522, 523, 524)))
# Phase 0 (joint review v9 R9-M5): 24 foundation seats + x outsiders that never sign; blocked iff x >= n - T*(n) + 1
def Tstar_small(n): return n - (n - 1) // 3       # n <= 97: T* = T_BFT
x = next(x for x in range(1, 40) if x >= (24 + x) - Tstar_small(24 + x) + 1)
print('R9-M5 arithmetic: smallest x of abstaining outsiders that blocks a 24 + x recheck set:', x, '; n = 24 alone tolerates', 24 - Tstar_small(24), 'missing')
# R9-M3 second bullet: recovery re-anchor against one voided veto (VOID_DELAY 3 d)
print('R9-M3(2): execution margin 1..2 d < VOID_DELAY 3 d =>', 'one voided veto of another shard\'s D1 chain makes the proposal miss RECOVER_EXEC_AGE_MAX')
