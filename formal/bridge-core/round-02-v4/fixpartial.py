#!/usr/bin/env python3
"""results.log: rewrite lines of runs that were stopped by hand / by timeout before TLC printed a verdict, using the
last Progress line of runs/<name>/tlc.log; drop lines of runs that never produced a Progress line (skipped)."""
import re, os
H = os.path.dirname(os.path.abspath(__file__)); p = os.path.join(H, 'results.log')
out = []
for l in open(p).read().split('\n'):
    m = re.match(r'(\S+) (CHECK|VETO|GEN) ([^|]*)\|([^|]*)\|', l)
    if not m or m.group(4).strip() or 'stopped by hand' in l: out.append(l); continue
    t, kind, nm = m.groups(); name = nm.split()[-1]
    log = os.path.join(H, 'runs', name, 'tlc.log')
    s = open(log).read() if os.path.exists(log) else ''
    pr = re.findall(r'Progress\((\d+)\) at [^:]+:\d+:\d+: ([\d,]+) states generated \([\d,]+ s/min\), ([\d,]+) distinct states found \([\d,]+ ds/min\), ([\d,]+) states left', s)
    if not pr: continue                      # skipped before it did any work
    d, g, ds, q = pr[-1]; g, ds, q = (x.replace(',', '') for x in (g, ds, q))
    ex = re.search(r'exit=(\d+) wall=(\d+)s', l) or re.search(r'exit=(\d+) wall=(\d+)s', s)
    exs = 'exit=%s wall=%ss' % (ex.group(1), ex.group(2)) if ex else 'exit=143 wall=?s'
    params = l.split('|')[-1].strip()
    if kind == 'CHECK':
        mx = lambda k: max([int(x) for x in re.findall(r'"%s", (\d+)' % k, s)] or [0])
        out.append('%s CHECK %s | stopped by hand (not finished) | maxstall=%d maxlive=%d maxrec=%d maxshard=%d | %s states generated, %s distinct states found, %s states left on queue. | depth %s | %s |  %s' % (t, name, mx('NEWMAX'), mx('NEWLIVE'), mx('NEWREC'), mx('NEWSHARD'), g, ds, q, d, exs, params))
    elif kind == 'VETO':
        out.append('%s VETO %s | stopped by hand (not finished) | %s states generated, %s distinct states found, %s states left on queue. | depth %s | %s |  %s' % (t, name, g, ds, q, d, exs, params))
    else:
        f = [x.strip() for x in l.split('|')]
        out.append('%s GEN %s | stopped by hand (not finished) | %s | %s states generated, %s distinct states found, %s states left on queue. | depth %s | %s | %s' % (t, nm.strip(), f[2] if len(f) > 2 else '', g, ds, q, d, exs, params))
open(p, 'w').write('\n'.join(out))
