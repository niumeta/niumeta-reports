#!/usr/bin/env python3
"""Assemble v10/README_v10.md from parts/*.md (in name order) + the run table (summ9.py) and (re)write the section
"第八轮（v10）" at the END of ../README.md: everything from that marker line to the end of the file is replaced; the seven
earlier rounds (everything before the marker) are not touched."""
import os, subprocess, glob
H = os.path.dirname(os.path.abspath(__file__))
txt = ''
for f in sorted(glob.glob(os.path.join(H, 'parts', '*.md'))): txt += open(f).read().rstrip() + '\n\n'
tab = subprocess.run(['python3', os.path.join(H, 'summ9.py')], capture_output=True, text=True).stdout
notes = [l.rstrip() for l in open(os.path.join(H, 'results.log')) if ' NOTE ' in l]
txt += '### R8-7 全部运行一览（由 `v10/results.log` 生成；同名运行取最后一次）\n\n' + tab + '\n'
txt += '`results.log` 的 `NOTE` 行（清单替换、按 PID 停止的运行、模块改动）：\n\n' + '\n'.join('- `%s`' % n.replace('`', "'") for n in notes) + '\n\n'
txt += open(os.path.join(H, 'stats10.out')).read().join(['附录 C.4 与复审 v10 数值复算（`stats10.py` / `stats10.out`）：\n\n```\n', '```\n'])
open(os.path.join(H, 'README_v10.md'), 'w').write(txt)
main = os.path.join(H, '..', 'README.md'); s = open(main).read()
mark = '\n## 第八轮（v10）：'
i = s.find(mark)
if i >= 0: s = s[:i]
else: open(os.path.join(H, 'README_before_round8.sha'), 'w').write(__import__('hashlib').sha256(s.encode()).hexdigest() + '\n')
s = s.rstrip('\n')
if i >= 0 and s.endswith('---'): s = s[:-3].rstrip('\n')
open(main, 'w').write(s + '\n\n---\n\n' + txt)
print(len(txt), 'chars;', txt.count('\n'), 'lines')
