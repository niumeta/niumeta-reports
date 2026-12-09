#!/usr/bin/env python3
"""Round 11, appendix C.5 (v13) #59, #60, #62, #65: independent re-computation (plain arithmetic; measured values come from
results.log and are quoted in R11-4)."""
D = 14400
print('#59 v13 CRV_BIND_BOOT = 53 d =', 53 * D, 'blocks; CRV_BIND_GEN = 35 d =', 35 * D, 'blocks (x 14 400 blocks / d); U_G 43 d =', 43 * D, 'blocks')
print('#59 v13 strict inequalities, delta_max = total lead of the committed header time over the Ethereum clock:')
for name, age, bind in (('in-window small epoch (approve up to AGED_STOP_MAX)', 51, 53), ('other D1 epochs (CRV_MAX_AGE)', 26, 35), ('D2 epochs (CRV_MAX_AGE)', 26, 43)):
    print('     %-52s %d d + delta_max < %d d  <=>  delta_max < %d d' % (name, age, bind, bind - age))
print('#59 v13 conjunction of block count and header time: released at real elapsed time T with BRATE x T >= 10 x B (blocks) and')
print('     T + DRIFT >= B (header time; DRIFT = lead gained since the last roster); the contract then sees the age T - DELTA (DELTA = lead of the')
print('     snapshot).  Blocks at nominal rate: T >= B, age >= B - DELTA: safe iff DELTA < B - limit, whatever DRIFT.  Header time only:')
print('     T >= B - DRIFT: safe iff DELTA + DRIFT < B - limit.  Block count only at rate r: T >= B / r:')
for r in (1.0, 1.05, 1.1, 1.4):
    print('       rate x%.2f: 53 d of blocks after %.1f real days (limit 51: %s); 35 d of blocks after %.1f real days (limit 26: %s)' % (r, 53 / r, 'safe' if 53 / r > 51 else 'NOT safe', 35 / r, 'safe' if 35 / r > 26 else 'NOT safe'))
print('     block count alone fails for the 53 d branch as soon as blocks are more than %.1f %% fast (53 / 51), for the 35 d branch %.1f %% (35 / 26)' % ((53 / 51 - 1) * 100, (35 / 26 - 1) * 100))
print('#60 v13 held D1 brake gap: P-iii expires <= s + 47 d, P-i proposed at age 47 (+1 granule), executes at 68 (+1); right to stop ends at 51:', 68 - 51, 'd + 1 granule =', 68 - 51 + 1, 'd')
print('#60b v13 not held, P-iii proposed at chain age a and never written: expiry a + 51, P-i the next day (a + 52), executes a + 73; gap = a + 73 - 51 = a + 22:',
      'a <= 26 ->', 26 + 22, 'd; a <= 47 ->', 47 + 22, 'd')
print('#62 v13 recovery t0 + 23 + k (3 + void latency):', [(k, l, 23 + k * (3 + l)) for k, l in ((0, 0), (1, 0), (1, 1), (2, 0), (2, 1), (3, 0), (3, 1))], '(+1 granule under non-strict header time)')
print('#65 N10-1 price: matured read failing while a P-i is pending: P-i proposed at chain age 27 (+1), lost at its readyAt (+21) at the latest, P-iii then + 21 (+ final 2): measured, see R11-4.2;')
print('     one voided veto at ripeness (P-iii unwritable but in the cell until readyAt + 30): measured, see R11-4.2')
