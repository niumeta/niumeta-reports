#!/usr/bin/env python3
"""cmpres13.py [pairs file]   outcome comparison of replays: for each "new=old" pair the result (holds / the violated property /
bounded) and the tracked maxima of the round-11 run (v13/results.log) against the round-10 run (../v12/results.log).
Prints only a summary and the pairs that differ (-v: all)."""
import re, sys, os
H = os.path.dirname(os.path.abspath(__file__))
def last(path):
    d = {}
    for l in open(path):
        m = re.match(r'\d\d:\d\d:\d\d GEN (\S+) (\S+) \| (.*?) \|(.*?)\| (.*?) \| depth', l)
        if not m: continue
        res = m.group(3)
        if 'No error' in res: r = 'holds'
        elif 'NOT FINISHED' in res: r = 'bounded'
        elif 'violated' in res:
            mm = re.search(r'(Invariant|property) (\S+)', res); r = 'violated ' + (mm.group(2) if mm else 'temporal')
        else: r = res[:50]
        ds = re.search(r'([\d,]+) distinct', m.group(5))
        d[m.group(2)] = (r, ' '.join(sorted(x for x in m.group(4).split() if not re.match(r'"NEW(BGAPE|PIDIS|PIDA|FBAGE)"', x))), int(ds.group(1).replace(',', '')) if ds else -1)
    return d
a = last(os.path.join(H, 'results.log')); b = last(os.path.join(H, '..', 'v12', 'results.log'))
pf = [x for x in sys.argv[1:] if not x.startswith('-')]; pf = pf[0] if pf else os.path.join(H, 'pairs13.txt')
same = diff = miss = 0
for p in open(pf).read().split():
    n, o = p.split('=')
    if n not in a or o not in b: miss += 1; print('MISSING  ', p) if '-m' in sys.argv else None; continue
    x, y = a[n], b[o]; ok = x[:2] == y[:2]
    same += ok; diff += not ok
    if not ok or '-v' in sys.argv: print('%-9s %-44s %-34s %-22s %9d | round 10: %-34s %-22s %9d' % ('same' if ok else 'DIFFERENT', n, x[0], x[1], x[2], y[0], y[1], y[2]))
print('pairs: %d same outcome (result and tracked maxima), %d different, %d not run yet' % (same, diff, miss))
