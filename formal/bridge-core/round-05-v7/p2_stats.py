#!/usr/bin/env python3
"""Probe P-2 (appendix C.3): the installed witness set is in the blocking region (adversary seats >= n - T*(n) + 1) and the
adversary withholds.  Each day a fraction of the seats is replaced (uniformly chosen seat leaves, the newcomer is the adversary's
with probability 0.3).  D_fix = first day on which the DERIVED pool is no longer blocking.  Under v7 the installed set does not
change by this (C.3 #17): recovery needs the adversary to release, or a re-pin proposed on or after D_fix (21 d time lock, c* at
proposal).  Reported: quantiles of D_fix and the share of runs with D_fix + 22 <= 49 (re-pin effective before the earliest exit).
Single-threaded Monte Carlo, seed fixed; no JVM."""
import random, math
def tstar(n):
    # n <= 97: T_BFT; larger n: table values of T(n) used in the text
    T = {129: 80, 232: 128, 262: 141}
    return n - (n - 1) // 3 if n <= 97 else T[n]
random.seed(20261128); RUNS = 4000; HORIZON = 120
print('  n   T*  block#  churn/day  start adv   D_fix median  p90   p99   P[D_fix <= 27]  P[still blocked at day 120]')
for n in (20, 40, 129, 232, 262):
    t = tstar(n); blk = n - t + 1
    for rate in (0.01, 0.02, 0.03):
        for extra in (0, 2):                      # adversary starts at the blocking number, or two seats above it
            a0 = blk + extra; ds = []
            for _ in range(RUNS):
                a = a0; d = 0
                while a >= blk and d < HORIZON:
                    d += 1; k = n * rate; m = int(k) + (random.random() < k - int(k))
                    for _ in range(m):
                        if random.random() < a / n: a -= 1          # an adversary seat leaves
                        if random.random() < 0.3: a += 1            # the newcomer is the adversary's
                ds.append(d if a < blk else HORIZON + 1)
            ds.sort(); q = lambda p: ds[min(len(ds) - 1, int(p * len(ds)))]
            print('%4d %4d %5d    %4.0f %%      %3d        %5s        %5s %5s   %5.1f %%         %5.1f %%' % (n, t, blk, rate * 100, a0,
                  q(0.5), q(0.9), q(0.99), 100.0 * sum(x <= 27 for x in ds) / RUNS, 100.0 * sum(x > HORIZON for x in ds) / RUNS))
