#!/usr/bin/env python3
"""Assemble v12/README_v12.md from parts/*.md (in name order) + the run table (summ12.py) + stats12.out, and APPEND it as the
section "第十轮（v12）" to ../README.md.  The nine earlier rounds are never rewritten: the first N bytes of ../README.md (N and
their SHA-256 were recorded in README_before_round10.size / .sha before this round wrote anything) are checked before and
after; a re-run replaces only what follows those N bytes."""
import os, subprocess, glob, hashlib, sys
H = os.path.dirname(os.path.abspath(__file__))
N = int(open(os.path.join(H, 'README_before_round10.size')).read()); SHA = open(os.path.join(H, 'README_before_round10.sha')).read().strip()
main = os.path.join(H, '..', 'README.md'); b = open(main, 'rb').read()
assert hashlib.sha256(b[:N]).hexdigest() == SHA, 'earlier rounds changed: stop'
txt = ''
for f in sorted(glob.glob(os.path.join(H, 'parts', '*.md'))): txt += open(f).read().rstrip() + '\n\n'
tab = subprocess.run(['python3', os.path.join(H, 'summ12.py')], capture_output=True, text=True).stdout
notes = [l.rstrip() for l in open(os.path.join(H, 'results.log')) if ' NOTE ' in l]
txt += '### R10-7 全部运行一览（由 `v12/results.log` 生成；同名运行取最后一次）\n\n' + tab + '\n'
txt += '`results.log` 的 `NOTE` 行（放宽运行、清单、按 PID 停止的运行、脚本改动）：\n\n' + '\n'.join('- `%s`' % n.replace('`', "'") for n in notes) + '\n\n'
txt += open(os.path.join(H, 'stats12.out')).read().join(['附录 C.5 数值复算（`stats12.py` / `stats12.out`；第 52–57 项为 `../v10/stats10.py` 原样重跑）：\n\n```\n', '```\n'])
open(os.path.join(H, 'README_v12.md'), 'w').write(txt)
if '--dry' in sys.argv: print('dry run:', len(txt), 'chars'); sys.exit(0)
out = b[:N] + ('\n---\n\n' + txt).encode()
open(main, 'wb').write(out)
b2 = open(main, 'rb').read()
assert hashlib.sha256(b2[:N]).hexdigest() == SHA
print(len(txt), 'chars;', txt.count('\n'), 'lines; section starts at line', b[:N].count(b'\n') + 3, '; prefix sha256 ok', SHA[:16])
