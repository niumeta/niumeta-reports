#!/usr/bin/env python3
"""summ5.py <regex> [<regex> ...]: markdown table of the results.log lines whose run name matches (last line per name wins)."""
import re, sys, os
HERE = os.path.dirname(os.path.abspath(__file__))
rows = {}
for ln in open(os.path.join(HERE, 'results.log')):
    f = [x.strip() for x in ln.rstrip('\n').split('|')]
    if len(f) < 6 or ' NOTE ' in f[0]: continue
    h = f[0].split()
    kind = h[1]; name = h[-1]; mod = h[2] if kind == 'GEN' else 'CoreV5'
    res = f[1]
    if 'No error' in res: r = '无违例'
    elif 'is violated' in res: r = '**违例** ' + re.sub(r'.*(Invariant|property) (\S+) is violated.*', r'`\2`', res)
    elif 'NOT FINISHED' in res: r = '未跑完（有界）'
    else: r = res[:60]
    m = re.search(r'([\d,]+) states generated, ([\d,]+) distinct states found(?:, ([\d,]+) states left)?', f[3])
    st = ('%s / %s' % (m.group(1), m.group(2)) + ('（队列余 %s）' % m.group(3) if m.group(3) and m.group(3) != '0' else '')) if m else ''
    dep = f[4].replace('depth', '').strip()
    wall = re.sub(r'.*wall=(\d+)s.*', r'\1s', f[5])
    rows[name] = (mod, name, r, f[2], st, dep, wall, f[6] if len(f) > 6 else '')
pats = [re.compile(p) for p in sys.argv[1:]]
print('| 运行 | 结果 | 度量 | 状态：生成 / 不同 | 深度 | 耗时 | 参数（其余为默认） |')
print('|---|---|---|---|---|---|---|')
for name, r in rows.items():
    if not any(p.search(name) for p in pats): continue
    par = r[7]
    if r[0] == 'CoreV5BA': par = open(os.path.join(HERE, 'runs', name, 'override.txt')).read().strip() if os.path.exists(os.path.join(HERE, 'runs', name, 'override.txt')) else par
    elif r[0] == 'CoreV5LQ':
        d = dict(x.split(' = ') for x in re.findall(r'\w+ = (?:"[^"]*"|\{[^}]*\}|\S+)', par) and [y for y in re.findall(r'\w+ = (?:"[^"]*"|\{[^}]*\}|\S+)', par)])
        par = ' '.join('%s=%s' % (k, d[k]) for k in ('Adv', 'GateL', 'Flood', 'OutMax', 'EthOutMax', 'Delay', 'FenceN') if k in d)
    print('| %s | %s | %s | %s | %s | %s | `%s` |' % (name, r[2], r[3].replace('"', ''), r[4], r[5], r[6], par))
