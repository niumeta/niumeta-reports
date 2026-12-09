#!/usr/bin/env python3
"""results.log -> markdown table rows (stdout).  usage: summ.py [prefix ...]"""
import sys, re, os
HERE = os.path.dirname(os.path.abspath(__file__))
pre = sys.argv[1:]
seen = {}
for l in open(os.path.join(HERE, 'results.log')):
    m = re.match(r'(\S+) (CHECK|VETO) (\S+) \| (.*?) \| (?:maxstall=(\d+) maxlive=(\d+) \| )?(\d+) states generated, (\d+) distinct states found, (\d+) states left on queue\. \| depth (\d*) \| exit=(\d+) wall=(\d+)s \|\s*(.*)$', l.strip())
    if not m: continue
    t, kind, name, res, ms, ml, gen, dist, left, depth, rc, wall, params = m.groups()
    if pre and not any(name.startswith(p) for p in pre): continue
    if 'No error' in res: r = '无违例'
    elif 'Temporal' in res: r = '**时序性质违例**'
    else:
        mm = re.search(r'Invariant (\w+) is violated', res); r = '**%s 违例**' % (mm.group(1) if mm else res)
    params = re.sub(r'\b(inv|prop|track)=\S*', '', params); params = re.sub(r'\s+', ' ', params).strip()
    inv = re.search(r'inv=(\S+)', l); prop = re.search(r'prop=(\S+)', l)
    chk = (inv.group(1) if inv else '') + ((' ; ' + prop.group(1)) if prop and prop.group(1) else '')
    chk = chk.replace('TypeOK,', '')
    complete = (left == '0') and 'No error' in res
    stopped = 'No error' not in res
    if 'track=0' in l: ms = ml = None
    seen[name] = '| %s | `%s` | %s | %s | %s | %s | %s / %s%s | %s | %ss |' % (
        name, params or '-', chk, r, (ms if ms is not None and complete else ('≥' + ms if ms else '-')) if kind == 'CHECK' else '-',
        (ml if ml is not None and complete else ('≥' + ml if ml else '-')) if kind == 'CHECK' else '-', gen, dist, '（在首个违例处停止）' if stopped else '', depth, wall)
print('| 运行 | 参数（其余默认） | 检查的性质 | 结果 | 最大停滞（天） | 最大 liveAge（天） | 状态：生成 / 不同 | BFS 深度 | 耗时 |')
print('|---|---|---|---|---|---|---|---|---|')
for k in sorted(seen): print(seen[k])
