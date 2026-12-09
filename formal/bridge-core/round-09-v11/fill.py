#!/usr/bin/env python3
"""fill the @@KEY@@ placeholders of parts/*.md from fills/KEY.md (one file per key); unfilled keys become a pending note.
usage: fill.py <src parts dir> <fills dir> <dst parts dir>"""
import os, re, sys, glob
src, fills, dst = sys.argv[1:4]
os.makedirs(dst, exist_ok=True)
F = {os.path.basename(f)[:-3]: open(f).read().strip() for f in glob.glob(os.path.join(fills, '*.md'))}
miss = set()
def rep(m):
    k = m.group(1)
    if k in F: return F[k]
    miss.add(k); return '**（运行在队列中，结果待填）**'
for f in sorted(glob.glob(os.path.join(src, '*.md'))):
    s = open(f).read()
    for _ in range(3): s = re.sub(r'@@([A-Z0-9_]+)@@', rep, s)
    open(os.path.join(dst, os.path.basename(f)), 'w').write(s)
print('unfilled:', sorted(miss))
