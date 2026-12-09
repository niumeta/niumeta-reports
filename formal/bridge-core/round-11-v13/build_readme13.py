#!/usr/bin/env python3
"""Assemble v13/README_v13.md from parts/*.md (in name order) + the run table (summ13.py) + stats13.out, and APPEND it as the
section "第十一轮（v13）" to ../README.md.  The ten earlier rounds are never rewritten: the first N bytes of ../README.md (N and
their SHA-256 were recorded in README_before_round11.size / .sha before this round wrote anything) are checked before and
after; a re-run replaces only what follows those N bytes (write to a temporary file in the same directory, then rename)."""
import os, subprocess, glob, hashlib, sys
H = os.path.dirname(os.path.abspath(__file__))
N = int(open(os.path.join(H, 'README_before_round11.size')).read()); SHA = open(os.path.join(H, 'README_before_round11.sha')).read().strip()
main = os.path.join(H, '..', 'README.md'); b = open(main, 'rb').read()
assert hashlib.sha256(b[:N]).hexdigest() == SHA, 'earlier rounds changed: stop'
txt = ''
for f in sorted(glob.glob(os.path.join(H, 'parts', '*.md'))): txt += open(f).read().rstrip() + '\n\n'
tab = subprocess.run(['python3', os.path.join(H, 'summ13.py')], capture_output=True, text=True).stdout
notes = [l.rstrip() for l in open(os.path.join(H, 'results.log')) if ' NOTE ' in l]
txt += '### R11-7 全部运行一览（由 `v13/results.log` 生成；同名运行取最后一次）\n\n' + tab + '\n'
txt += '`results.log` 的 `NOTE` 行（放宽运行、清单起止、脚本改动）：\n\n' + '\n'.join('- `%s`' % n.replace('`', "'") for n in notes) + '\n\n'
st = os.path.join(H, 'stats13.out')
if os.path.exists(st): txt += open(st).read().join(['附录 C.5 数值复算（`stats13.py` / `stats13.out`）：\n\n```\n', '```\n'])
if '--interim' in sys.argv:
    i = txt.index('\n') + 1
    txt = txt[:i] + '\n> **〔中间稿〕队列尚在运行；形如 `@…@` 的记号是待填占位符，运行一览只到写入时刻；以去掉本行的最终稿为准。**\n' + txt[i:]
tmp = os.path.join(H, '.README_v13.md.tmp'); open(tmp, 'w').write(txt); os.replace(tmp, os.path.join(H, 'README_v13.md'))
if '--dry' in sys.argv: print('dry run:', len(txt), 'chars'); sys.exit(0)
out = b[:N] + ('\n---\n\n' + txt).encode()
tmp = os.path.join(H, '..', '.README.md.round11.tmp'); open(tmp, 'wb').write(out); os.replace(tmp, main)
b2 = open(main, 'rb').read()
assert hashlib.sha256(b2[:N]).hexdigest() == SHA and len(b2) == len(out)
print(len(txt), 'chars;', txt.count('\n'), 'lines; section starts at line', b[:N].count(b'\n') + 3, '; prefix sha256 ok', SHA[:16], '; total bytes', len(b2))
