#!/usr/bin/env python3
"""Assemble README_v7.md from parts/*.md ('@@TABLE prefixes [--exact]' -> summ7.py output, '@@FILE name' -> file content in a code
block) and splice it into ../README.md after the round-4 section (between <!-- V6-END --> and <!-- V7-END -->)."""
import os, subprocess, glob, sys
H = os.path.dirname(os.path.abspath(__file__))
out = []
for p in sorted(glob.glob(os.path.join(H, 'parts', '*.md'))):
    for ln in open(p).read().split('\n'):
        if ln.startswith('@@TABLE '):
            out.append(subprocess.run([os.path.join(H, 'summ7.py')] + ln.split()[1:], capture_output=True, text=True).stdout.rstrip('\n'))
        elif ln.startswith('@@RAW '):
            out.append(open(os.path.join(H, ln.split()[1])).read().rstrip('\n'))
        elif ln.startswith('@@FILE '):
            out.append('```\n' + open(os.path.join(H, ln.split()[1])).read().rstrip('\n') + '\n```')
        else: out.append(ln)
    out.append('')
body = '\n'.join(out).rstrip('\n') + '\n'
open(os.path.join(H, 'README_v7.md'), 'w').write(body)
if '--dry' in sys.argv: print('dry: README_v7.md', len(body)); sys.exit(0)
rp = os.path.join(H, '..', 'README.md'); s = open(rp).read()
i = s.index('<!-- V6-END -->') + len('<!-- V6-END -->')
j = s.find('<!-- V7-END -->')
tail = s[j + len('<!-- V7-END -->'):] if j >= 0 else s[i:]
open(rp, 'w').write(s[:i] + '\n\n' + body + '\n<!-- V7-END -->' + tail)
print('README_v7.md', len(body), 'chars; README.md', len(open(rp).read()))
