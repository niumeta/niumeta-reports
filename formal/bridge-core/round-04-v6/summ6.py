#!/usr/bin/env python3
"""results.log -> markdown tables (one per name prefix group).  usage: summ6.py <prefix>[,<prefix>...] [--params]"""
import re, sys, os
H = os.path.dirname(os.path.abspath(__file__))
pref = sys.argv[1].split(','); showp = '--params' in sys.argv
rows = {}
for ln in open(os.path.join(H, 'results.log')):
    m = re.match(r'(\d\d:\d\d:\d\d) (CHECK|GEN \w+) (\S+) \| (.*)', ln.rstrip('\n'))
    if not m: continue
    name = m.group(3)
    if not any(name.startswith(p) for p in pref): continue
    f = [x.strip() for x in m.group(4).split('|')]
    res = f[0]
    res = res.replace('Model checking completed. No error has been found.', '无违例').replace('Error: Invariant ', '**违例** `').replace(' is violated.', '`')
    res = res.replace('Error: Action property ', '**违例** `').replace('NOT FINISHED (timeout): bounded result only', '未跑完（有界）')
    res = res.replace('Error: Temporal properties were violated.', '**违例**（时序性质）')
    met = f[1].replace('"', '')
    st = f[2]
    mm = re.match(r'([\d,]+) states generated, ([\d,]+) distinct states found, ([\d,]+) states left', st)
    st = '%s / %s%s' % (mm.group(1).replace(',', ''), mm.group(2).replace(',', ''), '' if mm.group(3) == '0' else '（队列余 %s）' % mm.group(3)) if mm else st
    dp = f[3].replace('depth ', '')
    wall = re.search(r'wall=(\d+)s', f[4]); wall = wall.group(1) + 's' if wall else ''
    rows[name] = (name, res, met, st, dp, wall, f[5] if len(f) > 5 else '')
print('| 运行 | 结果 | 度量 | 生成 / 不同状态 | 深度 | 用时 |' + (' 参数 |' if showp else ''))
print('|---|---|---|---|---|---|' + ('---|' if showp else ''))
for name in rows:
    r = rows[name]
    print('| %s | %s | %s | %s | %s | %s |' % r[:6] + (' `%s` |' % r[6] if showp else ''))
