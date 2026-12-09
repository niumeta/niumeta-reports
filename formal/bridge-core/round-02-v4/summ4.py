#!/usr/bin/env python3
"""v4/results.log -> markdown table rows.  usage: summ4.py KIND prefix[,prefix...]   KIND = CHECK | VETO | GEN"""
import sys, re, os
HERE = os.path.dirname(os.path.abspath(__file__))
def res_of(res, left, rc):
    if 'No error' in res: return '无违例'
    if 'Temporal' in res: return '**时序性质违例**'
    m = re.search(r'Invariant (\w+) is violated', res)
    if m: return '**%s 违例**' % m.group(1)
    m = re.search(r'Action property (\w+) is violated', res)
    if m: return '**%s 违例**' % m.group(1)
    if rc in ('124', '137', '143'): return '未跑完（已探索部分无违例）'
    return res.strip() or '未跑完（已探索部分无违例）'
def rows(kind, pre):
    seen = {}
    for l in open(os.path.join(HERE, 'results.log')):
        l = l.rstrip('\n')
        f = [x.strip() for x in l.split('|')]
        head = f[0].split()
        if len(head) < 3 or head[1] != kind: continue
        name = head[-1]
        if pre and not any(name.startswith(p) for p in pre): continue
        if kind == 'CHECK':
            if len(f) < 7: continue
            res, mx, st, depth, ex, params = f[1], f[2], f[3], f[4], f[5], f[6]
            m = re.match(r'(\d+) states generated, (\d+) distinct states found, (\d+) states left', st)
            gen, dist, left = m.groups() if m else ('?', '?', '?')
            rc = (re.search(r'exit=(\d+)', ex) or [0, '?'])[1]; wall = (re.search(r'wall=(\d+)', ex) or [0, '?'])[1]
            mm = dict(re.findall(r'(max\w+)=(\d+)', mx))
            inv = re.search(r'inv=(\S+)', params); prop = re.search(r'prop=(\S*)', params)
            chk = (inv.group(1) if inv else 'TypeOK,InvStall,InvConfirm') + ((' ; ' + prop.group(1)) if prop and prop.group(1) else ('' if prop else ' ; ExitLatch'))
            chk = chk.replace('TypeOK,', '').replace('TypeOK', '')
            p2 = re.sub(r'\b(inv|prop|track|trackrec)=\S*', '', params); p2 = re.sub(r'\s+', ' ', p2).strip()
            r = res_of(res, left, rc); complete = 'No error' in res and left == '0'
            pre_ = '' if complete else '≥'
            notrack = 'track=0' in params
            def v(k): return '-' if notrack else pre_ + mm.get(k, '0')
            seen[name] = '| %s | `%s` | %s | %s | %s | %s | %s | %s | %s / %s | %s | %ss |' % (
                name, p2 or '-', chk, r, v('maxstall'), v('maxlive'), v('maxrec'), v('maxshard'), gen, dist, depth.replace('depth', '').strip() or '-', wall)
        elif kind == 'VETO':
            if len(f) < 6: continue
            res, st, depth, ex, params = f[1], f[2], f[3], f[4], f[5]
            m = re.match(r'(\d+) states generated, (\d+) distinct states found, (\d+) states left', st)
            gen, dist, left = m.groups() if m else ('?', '?', '?')
            rc = (re.search(r'exit=(\d+)', ex) or [0, '?'])[1]; wall = (re.search(r'wall=(\d+)', ex) or [0, '?'])[1]
            inv = re.search(r'inv=(\S+)', params)
            p2 = re.sub(r'\binv=\S*', '', params).strip()
            seen[name] = '| %s | `%s` | %s | %s | %s / %s | %s | %ss |' % (name, p2, inv.group(1) if inv else 'InvV1,InvV2,InvV3,InvV4', res_of(res, left, rc), gen, dist, depth.replace('depth', '').strip(), wall)
        else:
            if len(f) < 7: continue
            res, mx, st, depth, ex, params = f[1], f[2], f[3], f[4], f[5], f[6]
            m = re.match(r'(\d+) states generated, (\d+) distinct states found, (\d+) states left', st)
            gen, dist, left = m.groups() if m else ('?', '?', '?')
            rc = (re.search(r'exit=(\d+)', ex) or [0, '?'])[1]; wall = (re.search(r'wall=(\d+)', ex) or [0, '?'])[1]
            cfg = os.path.join(HERE, 'runs', name, 'MC.cfg'); invs = ''
            if os.path.exists(cfg):
                invs = ','.join(x.split()[1] for x in open(cfg) if x.startswith(('INVARIANT', 'PROPERTY')) and not x.split()[1].startswith('Track'))
            mxs = ' '.join(x.replace('"', '') for x in mx.split()) if mx else ''
            seen[name] = '| %s | `%s` | %s | %s | %s | %s / %s | %s | %ss |' % (name, params, invs, res_of(res, left, rc), mxs or '-', gen, dist, depth.replace('depth', '').strip(), wall)
    return seen
def main():
    kind = sys.argv[1]; pre = sys.argv[2].split(',') if len(sys.argv) > 2 else []
    seen = rows(kind, pre)
    if kind == 'CHECK':
        print('| 运行 | 参数（其余为 v4 默认） | 性质 | 结果 | 最大停滞（天） | 最大 liveAge | 最长“停后恢复” | 按片最大停滞 | 状态：生成 / 不同 | BFS 深度 | 耗时 |')
        print('|---|---|---|---|---|---|---|---|---|---|---|')
    elif kind == 'VETO':
        print('| 运行 | 参数 | 性质 | 结果 | 状态：生成 / 不同 | BFS 深度 | 耗时 |'); print('|---|---|---|---|---|---|---|')
    else:
        print('| 运行 | 常量 | 性质 | 结果 | 记录到的最大值 | 状态：生成 / 不同 | BFS 深度 | 耗时 |'); print('|---|---|---|---|---|---|---|---|')
    for k in sorted(seen): print(seen[k])
if __name__ == '__main__': main()
