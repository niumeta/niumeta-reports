#!/usr/bin/env python3
"""results.log -> markdown table (one row per run, the LAST line of a name wins).  usage: summ13.py [prefix,prefix,...]"""
import re, sys, os
H = os.path.dirname(os.path.abspath(__file__))
pre = sys.argv[1].split(',') if len(sys.argv) > 1 else None
rows = {}
for l in open(os.path.join(H, 'results.log')):
    m = re.match(r'(\d\d:\d\d:\d\d) GEN (\S+) (\S+) \| (.*?) \| (.*)', l)
    if not m: continue
    t, mod, name, res, rest = m.groups()
    if pre and not any(name.startswith(p) for p in pre): continue
    st = re.search(r'([\d,]+) states generated.*?([\d,]+) distinct states found.*?([\d,]+) states left', rest)
    dp = re.search(r'depth (\S+)', rest); wl = re.search(r'wall=(\d+)s', rest); wk = re.search(r'workers=(\d+)', rest)
    mx = ' '.join('%s=%s' % (a.lower()[3:], b) for a, b in re.findall(r'"(NEW[A-Z0-9]+)"=(\d+)', rest))
    if 'No error' in res: r = '成立（穷尽）'
    elif 'NOT FINISHED' in res: r = ('未跑（开跑即按 PID 停止）' if not st else '**有界**（按 PID 停止，无违例）') if 'exit=143' in rest else '**有界**（未跑完，无违例）'
    elif 'unexpected exception' in res or 'Parsing or semantic' in res: r = '配置出错，无结果'
    elif 'violated' in res:
        mm = re.search(r'(Invariant|property) (\S+)', res); r = '违例 ' + (mm.group(2) if mm else '（时序 / 动作性质）')
    else: r = res[:60]
    rows[name] = '| `%s` | %s | %s | %s | %s | %s | %s |' % (name, mod.replace('Core', ''), r, (st.group(2).replace(',', '') if st else '-'),
        (dp.group(1) if dp else '-'), ((wl.group(1) + ' s') if wl else '-') + (('/' + wk.group(1)) if wk else ''), mx)
print('| 运行 | 模块 | 结果 | 不同状态数 | 深度 | 用时 / 线程 | 追踪量 |\n|---|---|---|---|---|---|---|')
for r in rows.values(): print(r)
