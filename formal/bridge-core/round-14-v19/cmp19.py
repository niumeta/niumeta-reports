#!/usr/bin/env python3
"""cmp19.py <new name>=<old name> ...   compare a round-14 run (v19/results.log, last line of the name) with a round-12 run
(../v16/results.log; falls back to this round's own log, then ../v13, ../v12): distinct states, generated states, states
left, verdict, tracked maxima.  One line per pair."""
import re, sys, os
H = os.path.dirname(os.path.abspath(__file__))
def last(path):
    d = {}
    if not os.path.exists(path): return d
    for l in open(path):
        m = re.match(r'\d\d:\d\d:\d\d GEN (\S+) (\S+) \| (.*?) \|(.*?)\| ([\d,]+) states generated, ([\d,]+) distinct states found, ([\d,]+) states left', l)
        if m: d[m.group(2)] = (m.group(1), 'OK' if 'No error' in m.group(3) else m.group(3)[:44], int(m.group(5).replace(',', '')), int(m.group(6).replace(',', '')), int(m.group(7).replace(',', '')), m.group(4).strip())
    return d
a = last(os.path.join(H, 'results.log'))
b = last(os.path.join(H, '..', 'v12', 'results.log')); b.update(last(os.path.join(H, '..', 'v13', 'results.log'))); b.update(a); b.update(last(os.path.join(H, '..', 'v16', 'results.log'))); b.update(last(os.path.join(H, '..', 'v17', 'results.log')))
same = diff = 0
for p in sys.argv[1:]:
    n, o = p.split('=')
    if n not in a or o not in b: print('MISSING', p); continue
    x, y = a[n], b[o]
    viol = x[1] != 'OK' and x[1] == y[1]     # a violation stops the workers at slightly different counts: verdict only
    okc = (x[3], x[4], x[1]) == (y[3], y[4], y[1]); okm = x[5] == y[5]
    ok = viol or (okc and okm); g = viol or x[2] == y[2]
    same += ok; diff += not ok
    tag = 'SAME' if ok else ('COUNT DIFFERS' if not okc else 'TRACKED DIFFER')
    print('%-38s %11d distinct gen %11d %-9s [%s] | %-36s %11d distinct gen %11d [%s] | %s%s' % (n, x[3], x[2], x[1], x[5], o, y[3], y[2], y[5], tag, '' if g or not ok else ' (generated differ)'))
print('pairs: %d same, %d different' % (same, diff))
