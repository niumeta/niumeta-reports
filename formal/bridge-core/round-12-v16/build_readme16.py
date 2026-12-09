#!/usr/bin/env python3
"""Assemble v16/README_v16.md from parts/*.md (in name order) + the run table (summ16.py) + stats16.out, and APPEND it as the
section "第十二轮（v16）" to ../README.md.  The eleven earlier rounds are never rewritten: the first N bytes of ../README.md (N and
their SHA-256 were recorded in README_before_round12.size / .sha before this round wrote anything) are checked before and
after; a re-run replaces only what follows those N bytes (write to a temporary file in the same directory, then rename)."""
import os, subprocess, glob, hashlib, sys
H = os.path.dirname(os.path.abspath(__file__))
N = int(open(os.path.join(H, 'README_before_round12.size')).read()); SHA = open(os.path.join(H, 'README_before_round12.sha')).read().strip()
main = os.path.join(H, '..', 'README.md'); b = open(main, 'rb').read()
assert hashlib.sha256(b[:N]).hexdigest() == SHA, 'earlier rounds changed: stop'
txt = ''
for f in sorted(glob.glob(os.path.join(H, 'parts', '*.md'))): txt += open(f).read().rstrip() + '\n\n'
# placeholders in the parts: @d:RUN@ distinct states, @x:RUN:KEY@ tracked maximum NEW<KEY>, @r:RUN@ verdict, @w:RUN@ wall / workers
import re
_rows = {}
for l in open(os.path.join(H, 'results.log')):
    m = re.match(r'\S+ GEN (\S+) (\S+) \| (.*?) \|(.*?)\| (.*)', l)
    if m: _rows[m.group(2)] = m
def _fmt(n): return '{:,}'.format(int(n.replace(',', ''))).replace(',', ' ')
def _ph(m):
    k, name = m.group(1), m.group(2); key = m.group(3)
    if name not in _rows: return '〔%s 未跑〕' % name
    r = _rows[name]; res, mx, rest = r.group(3), r.group(4), r.group(5)
    if k == 'd':
        st = re.search(r'([\d,]+) distinct states found', rest); return _fmt(st.group(1)) if st else '-'
    if k == 'x':
        v = re.search(r'"NEW%s"=(\d+)' % key, mx); return v.group(1) if v else '〔无 %s〕' % key
    if k == 'w':
        w = re.search(r'wall=(\d+)s workers=(\d+)', rest); return '%s s / %s 线程' % (w.group(1), w.group(2)) if w else '-'
    if k == 'r':
        if 'No error' in res: return '成立'
        if 'NOT FINISHED' in res: return '有界'
        v = re.search(r'(?:Invariant|property) (\S+) is violated', res); return '违例 `%s`' % v.group(1) if v else res[:40]
txt = re.sub(r'@([dxrw]):([A-Za-z0-9_]+)(?::([A-Z0-9]+))?@', _ph, txt)
# @BOUNDED@: every run whose LAST line is a bounded result (smoke runs S16_* left out); @NSMOKE@: number of S16_* runs
_bd = []
for n, r in _rows.items():
    if 'NOT FINISHED' in r.group(3) and not n.startswith('S16_'):
        st = re.search(r'([\d,]+) distinct states found', r.group(5)); _bd.append('`%s`（%s）' % (n, _fmt(st.group(1)) if st else '-'))
txt = txt.replace('@BOUNDED@', '、'.join(_bd) + '。')
txt = txt.replace('@NSMOKE@', str(len(set(n for n in _rows if n.startswith('S16_')))))
tab = subprocess.run(['python3', os.path.join(H, 'summ16.py')], capture_output=True, text=True).stdout
notes = [l.rstrip() for l in open(os.path.join(H, 'results.log')) if ' NOTE ' in l]
txt += '### R12-7 全部运行一览（由 `v16/results.log` 生成；同名运行取最后一次）\n\n' + tab + '\n'
txt += '`results.log` 的 `NOTE` 行（放宽运行、清单起止、脚本改动）：\n\n' + '\n'.join('- `%s`' % n.replace('`', "'") for n in notes) + '\n\n'
st = os.path.join(H, 'stats16.out')
if os.path.exists(st): txt += open(st).read().join(['附录 C.5 数值复算（`stats13.py` / `stats16.out`）：\n\n```\n', '```\n'])
if '--interim' in sys.argv:
    i = txt.index('\n') + 1
    txt = txt[:i] + '\n> **〔中间稿〕队列尚在运行；形如 `@…@` 的记号是待填占位符，运行一览只到写入时刻；以去掉本行的最终稿为准。**\n' + txt[i:]
tmp = os.path.join(H, '.README_v16.md.tmp'); open(tmp, 'w').write(txt); os.replace(tmp, os.path.join(H, 'README_v16.md'))
if '--dry' in sys.argv: print('dry run:', len(txt), 'chars'); sys.exit(0)
out = b[:N] + ('\n---\n\n' + txt).encode()
tmp = os.path.join(H, '..', '.README.md.round12.tmp'); open(tmp, 'wb').write(out); os.replace(tmp, main)
b2 = open(main, 'rb').read()
assert hashlib.sha256(b2[:N]).hexdigest() == SHA and len(b2) == len(out)
print(len(txt), 'chars;', txt.count('\n'), 'lines; section starts at line', b[:N].count(b'\n') + 3, '; prefix sha256 ok', SHA[:16], '; total bytes', len(b2))
