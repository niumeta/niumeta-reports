#!/usr/bin/env python3
"""README_v4.head.md + parts/*.md (+ results.log tables, parts/subst.txt) -> README_v4.md, spliced into ../README.md and
../README.tmpl.md between the markers <!-- V4-BEGIN --> / <!-- V4-END --> (appended when absent)."""
import re, os, subprocess
HERE = os.path.dirname(os.path.abspath(__file__)); UP = os.path.dirname(HERE)
SUBST = {}
sb = os.path.join(HERE, 'parts', 'subst.txt')
if os.path.exists(sb):
    for l in open(sb):
        if '=' in l: k, v = l.rstrip('\n').split('=', 1); SUBST[k] = v
head = open(os.path.join(HERE, 'README_v4.head.md')).read()
i = head.index('### R2-1 ')
P = lambda n: open(os.path.join(HERE, 'parts', n)).read().rstrip('\n') + '\n\n'
ORDER = ['p40_regress.md', 'p41_item1.md', 'p42_item2.md', 'p43_veto.md', 'p44_item4.md', 'p45_lq.md', 'p46_fq.md',
         'p47_latch.md', 'p48_pending.md', 'p5_head.md', 'p5_g1.md', 'p5_g2.md', 'p5_g3.md', 'p5_g45.md', 'p5_g6.md',
         'p5_g7.md', 'p5_g8.md', 'p6_limits.md']
t = head[:i] + P('p0_concl.md') + head[i:].rstrip('\n') + '\n\n' + ''.join(P(n) for n in ORDER)
for k, v in SUBST.items(): t = t.replace('@@%s@@' % k, v)
def table(m):
    return subprocess.run([os.path.join(HERE, 'summ4.py'), m.group(1), m.group(2)], capture_output=True, text=True).stdout.strip()
t = re.sub(r'@@T4:(CHECK|VETO|GEN):([A-Za-z0-9_,]+)@@', table, t)
left = sorted(set(re.findall(r'@@[A-Za-z0-9:_,]+@@', t)))
if left: print('UNFILLED:', left)
open(os.path.join(HERE, 'README_v4.md'), 'w').write(t)
B, E = '<!-- V4-BEGIN -->', '<!-- V4-END -->'
block = B + '\n\n---\n\n' + t.rstrip('\n') + '\n\n' + E + '\n'
for f in ('README.md', 'README.tmpl.md'):
    p = os.path.join(UP, f); s = open(p).read()
    if B in s and E in s: s = s[:s.index(B)] + block + s[s.index(E) + len(E):].lstrip('\n')
    else: s = s.rstrip('\n') + '\n\n' + block
    open(p, 'w').write(s)
print(len(t.splitlines()), 'lines')
