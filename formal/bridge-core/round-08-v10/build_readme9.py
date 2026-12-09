#!/usr/bin/env python3
"""Assemble v9/README_v9.md from parts/*.md (in name order) + the run table (summ9.py), and (re)write the section
"第七轮（v9）" at the END of ../README.md: everything from the marker line to the end of the file is replaced, the six
earlier rounds are not touched."""
import os, subprocess, glob
H = os.path.dirname(os.path.abspath(__file__))
txt = ''
for f in sorted(glob.glob(os.path.join(H, 'parts', '*.md'))): txt += open(f).read().rstrip() + '\n\n'
tab = subprocess.run(['python3', os.path.join(H, 'summ9.py')], capture_output=True, text=True).stdout
notes = [l.rstrip() for l in open(os.path.join(H, 'results.log')) if ' NOTE ' in l]
txt += '### R7-7 全部运行一览（由 `v9/results.log` 生成；同名运行取最后一次）\n\n' + tab + '\n'
txt += '`results.log` 的 `NOTE` 行（清单替换、按 PID 停止的运行、脚本改动）：\n\n' + '\n'.join('- `%s`' % n.replace('`', "'") for n in notes) + '\n\n'
txt += open(os.path.join(H, 'stats9.out')).read().join(['附录 C.4 数值复算（`stats9.py` / `stats9.out`）：\n\n```\n', '```\n'])
open(os.path.join(H, 'README_v9.md'), 'w').write(txt)
main = os.path.join(H, '..', 'README.md'); s = open(main).read()
mark = '\n## 第七轮（v9）：'
i = s.find(mark)
if i >= 0: s = s[:i]
s = s.rstrip('\n')
if s.endswith('---'): s = s[:-3].rstrip('\n')
open(main, 'w').write(s + '\n\n---\n\n' + txt)
print(len(txt), 'chars;', txt.count('\n'), 'lines')
