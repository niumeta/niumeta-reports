#!/usr/bin/env python3
"""README.tmpl.md + results.log + notes.py -> README.md"""
import re, os, subprocess, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import notes
t = open(os.path.join(HERE, 'README.tmpl.md')).read()
def table(m):
    pre = m.group(1).split(',')
    return subprocess.run([os.path.join(HERE, 'summ.py')] + pre, capture_output=True, text=True).stdout.strip()
t = re.sub(r'@@TABLE:([A-Za-z0-9,]+)@@', table, t)
for k, v in notes.N.items(): t = t.replace('@@%s@@' % k, v)
left = sorted(set(re.findall(r'@@[A-Za-z0-9]+@@', t)))
if left: print('UNFILLED:', left)
open(os.path.join(HERE, 'README.md'), 'w').write(t)
print(len(t.splitlines()), 'lines')
