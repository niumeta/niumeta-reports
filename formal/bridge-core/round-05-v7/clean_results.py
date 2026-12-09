#!/usr/bin/env python3
"""End-of-round clean-up of results.log (run only when no JVM is active): the raw log is kept as results.raw.log.
Removed: start-up failures (no model checking happened), superseded lines of a run name that was run again (the last line counts),
and the lines the NOTEs declare void.  NOTE lines stay."""
import re, shutil, os
H = os.path.dirname(os.path.abspath(__file__)); p = os.path.join(H, 'results.log')
shutil.copy(p, os.path.join(H, 'results.raw.log'))
VOID = {'Q7_base', 'V7_CUR_n129_a44_hv44_vl1'}
lines = open(p).read().split('\n'); last = {}
def name(l):
    m = re.match(r'\S+ (?:GEN \S+|CHECK) (\S+) \|', l); return m.group(1) if m else None
for i, l in enumerate(lines):
    n = name(l)
    if n: last[n] = i
out = []; dropped = 0
for i, l in enumerate(lines):
    n = name(l)
    if n and ('TLC threw an unexpected exception' in l or 'Parsing or semantic analysis failed' in l or last[n] != i or n in VOID):
        dropped += 1; continue
    out.append(l)
open(p, 'w').write('\n'.join(out))
print('dropped', dropped, 'lines; kept', sum(1 for l in out if name(l)), 'result lines,', sum(1 for l in out if ' NOTE ' in l), 'notes')
