#!/usr/bin/env python3
"""Builds README_v5.md from README_v5.head.md (lines '<!--TABLE: regex regex ...-->' are replaced by summ5.py tables)
and splices it into ../README.md between <!-- V5-BEGIN --> and <!-- V5-END --> (appended after the round-2 section)."""
import os, re, subprocess
HERE = os.path.dirname(os.path.abspath(__file__))
out = []
for ln in open(os.path.join(HERE, 'README_v5.head.md')):
    m = re.match(r'<!--TABLE:(.*)-->\s*$', ln)
    if m:
        out.append(subprocess.run([os.path.join(HERE, 'summ5.py')] + m.group(1).split(), capture_output=True, text=True).stdout)
    else:
        out.append(ln)
body = ''.join(out)
open(os.path.join(HERE, 'README_v5.md'), 'w').write(body)
top = os.path.join(HERE, '..', 'README.md')
s = open(top).read()
blk = '<!-- V5-BEGIN -->\n' + body + '\n<!-- V5-END -->\n'
if '<!-- V5-BEGIN -->' in s:
    s = re.sub(r'<!-- V5-BEGIN -->.*<!-- V5-END -->\n', lambda _: blk, s, flags=re.S)
else:
    s = s.rstrip('\n') + '\n\n---\n\n' + blk
open(top, 'w').write(s)
print(len(body), 'bytes')
