#!/usr/bin/env python3
"""Round 10, appendix C.5 #58-#64: independent re-computation (plain arithmetic; the measured values come from results.log)."""
print('#58 storage packing: per chain gen u32 + retired bool(8) + authGen u32 + provGen u32 =', 32 + 8 + 32 + 32, 'bits;',
      'chainOp first slot kind u8 + readyAt u64 + genSnap u32 + recSnap u64 =', 8 + 64 + 32 + 64, 'bits;',
      'addOp first slot kind u8 + readyAt u64 + shard u16 =', 8 + 64 + 16, 'bits (all < 256)')
print('#59 U_E^boot = AGED_STOP_MAX + 2 d =', 51 + 2, 'd;', 53, 'x 14 400 blocks/d =', 53 * 14400, 'blocks')
print('#59 I-79 margin: a key is for sale when header time >= start + U; the contract age then is U - delta (delta = header time ahead of the',
      'Ethereum clock); approve is accepted while age <= 51:')
for u in (35, 51, 52, 53, 54):
    print('     U = %d: safe iff delta < %d d' % (u, u - 51) if u > 51 else '     U = %d: never safe (age %d <= 51 at delta = 0)' % (u, u))
print('#60 held D1 brake gap: P-iii proposed at p, rec_p snapshot r0 in [p - 3, p), the small record past it s >= r0 + 7 > p + 4;',
      'P-iii expires at p + 51 <= s + 47; P-i proposed at age 47 (+1), executed at 68 (+1); stop right of act[0] ends at 51:', 68 - 51, 'd (+1 day step)')
print('#60b not held (the P-iii displaced a P-i at chain age a <= 47 and could not be written at readyAt): P-i again at a + 52, executed',
      'a + 73: gap a + 22, up to', 47 + 22, 'd')
print('#61 R11-M4: both exit clocks full at T_s + (49..55); proposeHot without exit needs execution before that: T_s + (%d..%d);' % (49 - 21, 55 - 21),
      'T_s at epoch age 2..9 => signing age %d..%d' % (28 + 2, 34 + 9))
print('#62 recovery latency t0 + 23 + k (3 + void latency):', [(k, l, 23 + k * (3 + l)) for k, l in ((0, 0), (1, 0), (1, 1), (2, 0), (2, 1), (3, 0), (3, 1))])
print('#64 in-window small epoch: n = 7 -> T_act', 7 - (7 - 1) // 3, 'keys, n = 10 -> T_act', 10 - (10 - 1) // 3, 'keys; stake 0 (seat <= 10) or 2 000 nUSD:',
      'at most', 5 * 2000, '/', 7 * 2000, 'nUSD')
