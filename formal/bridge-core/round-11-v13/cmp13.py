#!/usr/bin/env python3
"""cmp13.py <new name>=<round-10 name> ...   compare the distinct-state count (and result) of a round-11 run (v13/results.log,
last line of the name) with a round-10 run (../v12/results.log, last line of the name).  One line per pair.  The numbers
of GENERATED states are printed but not compared: Next of CoreV13D1Auth is split into more top-level disjuncts (TLC counts
successors per disjunct), the state graph is the same."""
import re, sys, os
H = os.path.dirname(os.path.abspath(__file__))
def last(path):
    d = {}
    for l in open(path):
        m = re.match(r'\d\d:\d\d:\d\d GEN (\S+) (\S+) \| (.*?) \|(.*?)\| ([\d,]+) states generated, ([\d,]+) distinct states found, ([\d,]+) states left', l)
        if m: d[m.group(2)] = (m.group(1), 'OK' if 'No error' in m.group(3) else m.group(3)[:44], int(m.group(5).replace(',', '')), int(m.group(6).replace(',', '')), int(m.group(7).replace(',', '')), m.group(4).strip())
    return d
a = last(os.path.join(H, 'results.log')); b = last(os.path.join(H, '..', 'v12', 'results.log'))
same = diff = 0
for p in sys.argv[1:]:
    n, o = p.split('=')
    if n not in a or o not in b: print('MISSING', p); continue
    x, y = a[n], b[o]
    ok = (x[3], x[4], x[1], x[5]) == (y[3], y[4], y[1], y[5])
    same += ok; diff += not ok
    print('%-34s %12d distinct %-9s gen %11d | %-34s %12d distinct gen %11d | %s %s' % (n, x[3], x[1], x[2], o, y[3], y[2], 'SAME' if ok else 'DIFFERENT', x[5]))
print('pairs: %d same, %d different' % (same, diff))
