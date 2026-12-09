#!/usr/bin/env python3
"""summ7.py <prefix>[,<prefix>...] [--exact]   markdown table of the result lines in results.log whose run name starts with a prefix
(the last line per name counts).  Columns: run | result | metrics | distinct / generated | depth | wall."""
import re, sys, os
H = os.path.dirname(os.path.abspath(__file__))
pref = sys.argv[1].split(','); exact = '--exact' in sys.argv
nots = [a[6:].split(',') for a in sys.argv if a.startswith('--not=')]; nots = nots[0] if nots else []
rows = {}
for ln in open(os.path.join(H, 'results.log')):
    m = re.match(r'(\S+) (GEN \S+|CHECK) (\S+) \| (.*?) \| (.*?)\| (.*?) \| depth (\S+) \| (.*?) \|', ln)
    if not m: continue
    name = m.group(3)
    if not any((name == p) if exact else name.startswith(p) for p in pref): continue
    if any(x in name for x in nots): continue
    rows[name] = m
def res(r):
    if 'No error' in r: return '无违例（穷尽）'
    m = re.search(r'Invariant (\w+) is violated', r)
    if m: return '**违例** `%s`' % m.group(1)
    m = re.search(r'Action property (\w+) is violated', r)
    if m: return '**违例** `%s`' % m.group(1)
    if 'Temporal' in r: return '**违例**（时序性质）'
    if 'NOT FINISHED' in r: return '未跑完（有界）'
    return r.strip()[:60]
print('| 运行 | 结果 | 度量 | 不同状态 / 生成 | 深度 | 用时 |'); print('|---|---|---|---|---|---|')
for name, m in rows.items():
    st = m.group(6); g = re.search(r'([\d,]+) states generated, ([\d,]+) distinct', st)
    stt = '%s / %s' % (g.group(2), g.group(1)) if g else '—'
    w = re.search(r'wall=(\d+)s', m.group(8)); mx = m.group(5).strip().replace('"', '').replace('NEW', '')
    print('| `%s` | %s | %s | %s | %s | %s s |' % (name, res(m.group(4)), mx or '—', stt, m.group(7).replace('(progress)', '（进度）').replace('(trace)', '（轨迹）'), w.group(1) if w else '?'))
