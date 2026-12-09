#!/usr/bin/env python3
"""Assemble v8/README_v8.md from parts/ + the run table (summ8.py) and (re)write the section "第六轮（v8）" at the end of
../README.md (everything from the marker line to the end of the file is replaced; the earlier rounds are untouched)."""
import os, subprocess
H = os.path.dirname(os.path.abspath(__file__))
order = ['00_head.md', '05_bounded.md', '10_files.md', '15_props.md', '20_p1.md', '20_p1b.md', '20_p2.md', '20_p3.md',
         '30_findings_a.md', '30_findings_b_head.md', '30_findings_b_tail.md', '40_limits.md']
txt = ''
rd = lambda p: open(os.path.join(H, 'parts', p)).read().rstrip() + '\n\n'
for p in order:
    if p.startswith('30_findings'): continue
    f = os.path.join(H, 'parts', p)
    if p == '40_limits.md':      # findings in the order N-1, N-2, N-3 ... N-8, N-9, N-10
        fa, bh, bt = rd('30_findings_a.md'), rd('30_findings_b_head.md'), rd('30_findings_b_tail.md')
        i, j = fa.index('#### N-3'), bt.index('#### N-9')
        txt += fa[:i] + bh.rstrip() + '\n' + bt[:j] + fa[i:] + bt[j:]
    if os.path.exists(f): txt += open(f).read().rstrip() + '\n\n'
    else: txt += '<!-- missing part %s -->\n\n' % p
tab = subprocess.run(['python3', os.path.join(H, 'summ8.py')], capture_output=True, text=True).stdout
notes = [l.rstrip() for l in open(os.path.join(H, 'results.log')) if ' NOTE ' in l]
txt += '### R6-7 全部运行一览（由 `results.log` 生成；同名运行取最后一次）\n\n' + tab + '\n'
txt += '`results.log` 的 `NOTE` 行（清单替换、手动停止、作废的结果）：\n\n' + '\n'.join('- `%s`' % n.replace('`', "'") for n in notes) + '\n\n'
txt += open(os.path.join(H, 'stats8.out')).read().join(['附录 C.4 数值核对（`stats8.out`）：\n\n```\n', '```\n'])
open(os.path.join(H, 'README_v8.md'), 'w').write(txt)
main = os.path.join(H, '..', 'README.md'); s = open(main).read()
mark = '\n## 第六轮（v8）：'
i = s.find(mark)
if i >= 0: s = s[:i]
s = s.rstrip('\n') + '\n\n---\n\n' + txt if not s.rstrip('\n').endswith('---') else s.rstrip('\n') + '\n\n' + txt
open(main, 'w').write(s)
print(len(txt), 'chars;', txt.count('\n'), 'lines')
