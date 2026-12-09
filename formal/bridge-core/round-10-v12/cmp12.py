#!/usr/bin/env python3
"""cmp12.py <new name>=<round-9 name> ...   compare distinct / generated state counts of a round-10 run (v12/results.log, last
line of the name) with a round-9 run (../v11/results.log, last line of the name).  Prints one line per pair."""
import re, sys, os
H = os.path.dirname(os.path.abspath(__file__))
def last(path):
    d = {}
    for l in open(path):
        m = re.match(r'\d\d:\d\d:\d\d GEN (\S+) (\S+) \| (.*?) \|.*?([\d,]+) states generated, ([\d,]+) distinct states found, ([\d,]+) states left', l)
        if m: d[m.group(2)] = (m.group(1), 'OK' if 'No error' in m.group(3) else m.group(3)[:40], int(m.group(4).replace(',', '')), int(m.group(5).replace(',', '')), int(m.group(6).replace(',', '')))
    return d
a = last(os.path.join(H, 'results.log')); b = last(os.path.join(H, '..', 'v11', 'results.log'))
for p in sys.argv[1:]:
    n, o = p.split('=')
    if n not in a or o not in b: print('MISSING', p); continue
    x, y = a[n], b[o]
    print('%-34s %-14s %12d distinct %-9s | %-34s %-14s %12d distinct | %s' % (n, x[0], x[3], x[1], o, y[0], y[3],
          'SAME' if (x[3], x[4], x[1]) == (y[3], y[4], y[1]) else 'DIFFERENT'))
