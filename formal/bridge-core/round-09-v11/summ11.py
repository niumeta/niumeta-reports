#!/usr/bin/env python3
"""results.log -> markdown table (one row per run, the LAST line of a name wins).  usage: summ9.py [prefix,prefix,...]"""
import re, sys, os
H = os.path.dirname(os.path.abspath(__file__))
pre = sys.argv[1].split(',') if len(sys.argv) > 1 else None
rows = {}
for l in open(os.path.join(H, 'results.log')):
    m = re.match(r'(\d\d:\d\d:\d\d) (GEN \S+|CHECK) (\S+) \| (.*?) \| (.*)', l)
    if not m: continue
    t, kind, name, res, rest = m.groups()
    if pre and not any(name.startswith(p) for p in pre): continue
    st = re.search(r'([\d,]+) states generated.*?([\d,]+) distinct states found.*?([\d,]+) states left', rest)
    dp = re.search(r'depth (\S+)', rest); wl = re.search(r'wall=(\d+)s', rest)
    mx = ' '.join('%s=%s' % (a.lower()[3:], b) for a, b in re.findall(r'"(NEW[A-Z0-9]+)"=(\d+)', rest))
    mm = re.search(r'maxstall=(\d+) maxlive=(\d+)', rest)
    if mm: mx = 'stall<=%s live<=%s' % mm.groups()
    if 'No error' in res: r = '成立（穷尽）'
    elif 'NOT FINISHED' in res: r = '**有界**（未跑完，无违例）'
    elif 'violated' in res: r = '违例 ' + (re.search(r'(Invariant|property) (\S+)', res).group(2) if re.search(r'(Invariant|property) (\S+)', res) else res)
    else: r = res[:60]
    fin = st and st.group(3) == '0'
    rows[name] = '| `%s` | %s | %s | %s | %s | %s | %s |' % (name, kind.replace('GEN ', '').replace('CHECK', 'CoreV8 (main)'), r,
        (st.group(2).replace(',', '') if st else '-'), (dp.group(1) if dp else '-'), (wl.group(1) + ' s' if wl else '-'), mx)
print('| 运行 | 模块 | 结果 | 不同状态数 | 深度 | 用时 | 追踪量 |\n|---|---|---|---|---|---|---|')
for r in rows.values(): print(r)
