#!/usr/bin/env python3
"""Exact (rational) checks of the balance-witness numbers of CORE v6 4.6.1 / 4.6.3 (appendix C.3 #7, #9, #17, probe P-1,
C.5).  No JVM.  Output: ba_stats6.out"""
from fractions import Fraction as Fr
from math import comb
def tails(n, p):                 # t[k] = P[Bin(n,p) >= k], exact; integer numerators over den**n
    num, den = p.numerator, p.denominator; q = den - num
    t = [0] * (n + 2); c = 1; pw = [1] * (n + 1); qw = [1] * (n + 1)
    for i in range(1, n + 1): pw[i] = pw[i - 1] * num; qw[i] = qw[i - 1] * q
    for k in range(n, -1, -1): t[k] = t[k + 1] + comb(n, k) * pw[k] * qw[n - k]
    D = den ** n
    return [Fr(x, D) for x in t] if n <= 0 else _T(t, D)
class _T:
    """lazy exact tails: integer numerators over a common denominator"""
    def __init__(s, t, D): s.t, s.D = t, D
    def __getitem__(s, k): return Fr(s.t[k], s.D)
    def le(s, k, x): return s.t[k] * x.denominator <= x.numerator * s.D
P30, P35 = Fr(3, 10), Fr(7, 20)
FS30 = tails(129, P30)[80]; FS35 = tails(129, P35)[80]
def f(x): return '%.2e' % float(x)
print('F*   = P[Bin(129,3/10) >= 80] =', f(FS30), '   (text: 5.836e-14)')
print('F*35 = P[Bin(129,7/20) >= 80] =', f(FS35), '   (text: 3.839e-10)')
T, T30, T35, TL30, TL35 = {}, {}, {}, {}, {}
for n in range(20, 513):
    a = tails(n, P30); b = tails(n, P35); TL30[n] = a; TL35[n] = b
    t30 = next((t for t in range(n + 2) if a.le(t, FS30)), None); t35 = next((t for t in range(n + 2) if b.le(t, FS35)), None)
    T30[n], T35[n] = t30, t35
    t = max(t30, t35, n // 2 + 1)
    T[n] = t if t <= n else None
print('smallest n with T(n) <= n:', min(n for n in T if T[n] is not None), '  (text: 26)')
_bc = {}
def block(n, pa, off=Fr(0)):     # adversary seats abstain; honest seats permanently offline w.p. off
    if (n, pa, off) not in _bc:
        r = pa + (1 - pa) * off
        tl = TL30[n] if (pa, off) == (P30, 0) else TL35[n] if (pa, off) == (P35, 0) else tails(n, r)
        _bc[(n, pa, off)] = tl[n - T[n] + 1]
    return _bc[(n, pa, off)]
text = {96: (65, 31), 129: (80, 49), 160: (95, 65), 196: (112, 84), 220: (123, 97), 232: (128, 104), 250: (136, 114), 300: (158, 142),
        325: (169, 156), 400: (201, 199), 512: (257, 255)}
print('\n n    T(n) text  binding   maxUnsigned  block30   block30+2%  block35   forge30   forge35   2T-n')
bad = []
for n in sorted(text):
    t = T[n]; bind = [k for k, v in (('T30', T30[n]), ('T35', T35[n]), ('maj', n // 2 + 1)) if v == t]
    if (t, n - t) != text[n]: bad.append(n)
    print('%4d %5d %-5s %-9s %6d       %-9s %-10s %-9s %-9s %-9s %d' % (n, t, 'ok' if (t, n - t) == text[n] else 'DIFF', '/'.join(bind), n - t,
          f(block(n, P30)), f(block(n, P30, Fr(2, 100))), f(block(n, P35)), f(TL30[n][t]), f(TL35[n][t]), 2 * t - n))
print('rows of table BA-T that differ from the text:', bad or 'none')
# C.3 #9 InvQuorumIntersect
mi = min(2 * T[n] - n for n in range(26, 513))
print('\n#9 InvQuorumIntersect: min over n in 26..512 of 2T(n) - n =', mi, '(>= 1 required)')
nomaj = {n: max(T30[n], T35[n]) for n in range(26, 513)}
viol = [n for n in range(26, 513) if 2 * nomaj[n] - n < 1]
print('   negative control (majority term dropped): first n with 2T - n < 1:', viol[0] if viol else None, '; count', len(viol), '(text: n >= 408)')
print('   first n where the majority term binds:', next(n for n in range(26, 513) if T[n] == n // 2 + 1 and T[n] > max(T30[n], T35[n])))
# BA_OPEN_N_MIN
for bstar in (Fr(1, 10**4), Fr(1, 10**5), Fr(1, 10**6), Fr(1, 10**7)):
    ok = [n for n in range(26, 513) if all(block(m, P30) <= bstar for m in range(n, 513))]
    print('min n with block30(m) <= %s for all m in n..512: %s' % (f(bstar), ok[0] if ok else None))
print('   (text: 192 / 212 / 232 / 250)')
# probe P-1
print('\nP-1: probability that one formation is blocked by the adversary alone (+ honest members permanently offline)')
print(' n    adv   off0      off2%     off5%')
for n in (232, 250, 325, 512):
    for pa, nm in ((P30, '30%'), (P35, '35%')):
        print('%4d  %s  %-9s %-9s %-9s' % (n, nm, f(block(n, pa)), f(block(n, pa, Fr(2, 100))), f(block(n, pa, Fr(5, 100)))))
print('   (text, 232: 6.9e-7 / 1.6e-5 (30%, 0 / 2%), 8.0e-4 (35%); 325: 3.5e-12 / 6.6e-10, 5.6e-7)')
# C.3 #17 InvPoolNoSelfSelect, negative control: rest-area filter
n = 196; adv = 98
print('\n#17 negative control (rest-area eligibility E1-E5): shard of 325 experts, 30%% adversary = 98 seats staying in the rest area;')
print('   rest pool = 325 - 129 = %d, adversary share %.0f%%, blocking number n - T(n) + 1 = %d; adversary seats %d >= %d: %s' % (
      n, 100 * adv / n, n - T[n] + 1, adv, n - T[n] + 1, adv >= n - T[n] + 1))
print('   v6 pool (all 325): expected adversary seats 97.5, blocking number %d, forging number T = %d' % (325 - T[325] + 1, T[325]))
# C.3 #7 InvUnbondE
N, TPEND, DAY = 28, 1, 1
TTL = N + TPEND + DAY; EV = TTL + 3; UE = EV + 2
print('\n#7 InvUnbondE (days): BA_SET_TTL = N + T_PEND + DAY = %d; a signature is accepted <= tau_origin + %d, takes effect (maturity)' % (TTL, TTL))
print('   <= tau_origin + %d; evidence admissible <= tau_origin + BA_EV_HORIZON = %d; stake locked >= t_exit + U_E >= tau_origin + %d' % (TTL + TPEND, EV, UE))
print('   effect before unlock: %s; evidence window inside lock: %s' % (TTL + TPEND < UE, EV <= UE))
for ue in (32,):
    print('   negative control U_E = %d: effect before unlock: %s; evidence window inside lock: %s' % (ue, TTL + TPEND < ue, EV <= ue))
print('   negative control BA_EV_HORIZON unset (evidence admissible for ever): inside lock: False')
# block-height form of the horizon: 475 200 blocks = 33 d at 6 s; 504 000 blocks = 35 d
print('   475200 blocks * 6 s = %.1f d; 504000 blocks * 6 s = %.1f d' % (475200 * 6 / 86400, 504000 * 6 / 86400))
# J-1 residue: void signatures invalidated by joins / partial leaves
print('\nC.1 #4 (arithmetic, see CoreV6Wd nchg runs): A - T_stop + 1 vs 2(A - T_stop) for the largest minority A = maj - 1')
for n in (21, 59, 129, 257, 385):
    t = n // 3 + 1; maj = n // 2 + 1; a = maj - 1
    print('   n = %3d: T_stop %3d, A = %3d: text bound %3d; joins + partial leaves %3d' % (n, t, a, a - t + 1, 2 * (a - t)))
# convention check for the "+2 %" column: 2 % of the HONEST members (r = pa + (1 - pa) * 0.02) vs 2 % of ALL seats (r = pa + 0.02)
print('\n"+2%" column convention: n, block(30% + 2% of honest), block(30% + 2% of all seats), text')
txt2 = {96: '0.43', 129: '6.9e-2', 160: '1.1e-2', 196: '4.9e-4', 220: '7.6e-5', 232: '1.6e-5', 250: '2.0e-6', 300: '8.0e-9', 325: '6.6e-10', 400: '3.4e-14', 512: '1.9e-17'}
for n in sorted(txt2):
    print('  %4d  %-9s %-9s %s' % (n, f(block(n, P30, Fr(2, 100))), f(tails(n, Fr(32, 100))[n - T[n] + 1]), txt2[n]))
print('  35%% + 2%% of all seats at 232: %s; 325: %s' % (f(tails(232, Fr(37, 100))[232 - T[232] + 1]), f(tails(325, Fr(37, 100))[325 - T[325] + 1])))
print('  deterministic offline count k (adversary alone needs n - T + 1 - k): n, k=floor(.02n), k=ceil(.02n), k=round(.02*.7n), text')
from math import floor, ceil
for n in sorted(txt2):
    b = n - T[n] + 1
    print('  %4d  %-9s %-9s %-9s %s' % (n, f(TL30[n][b - floor(.02 * n)]), f(TL30[n][b - ceil(.02 * n)]), f(TL30[n][b - round(.014 * n)]), txt2[n]))
