#!/usr/bin/env python3
"""Compact a TLC counterexample (tlc.log) of CoreV4 into one line per day.
usage: trace.py <tlc.log> [last_n]"""
import sys, re
def main():
    s = open(sys.argv[1]).read(); last = int(sys.argv[2]) if len(sys.argv) > 2 else 0
    parts = re.split(r'\nState (\d+): <([^\n]*)>\n', s)
    if len(parts) < 4: print('no trace in', sys.argv[1]); return
    hdr = parts[0].strip().split('\n')
    for l in hdr:
        if 'violated' in l or 'Error:' in l: print('#', l)
    rows = []
    for i in range(1, len(parts) - 2, 3):
        num, body = parts[i], parts[i + 2]
        body = body.split('\n\n')[0]
        v = {}
        for m in re.finditer(r'/\\ (\w+) = (.*?)(?=\n/\\ |\Z)', body, re.S): v[m.group(1)] = ' '.join(m.group(2).split())
        def ents(txt):
            out = []
            for cm in re.finditer(r'<<(\w+), (\d)>> :>\s*<<(.*?)>>(?= @@|\s*\)|$)', txt):
                es = []
                for em in re.finditer(r'\[typ \|-> "(.)", age \|-> (\d+), su \|-> (\d+), sa \|-> (\d+), ban \|-> (\w+)\]', cm.group(3)):
                    t, a, su, sa, ban = em.groups()
                    if t == '-': es.append('-'); continue
                    x = '%s%s' % (t, a)
                    if su != '0': x += '[stop %sd,since %s]' % (su, sa)
                    if ban == 'TRUE': x += '(ban)'
                    es.append(x)
                out.append('%s.D%s:%s' % (cm.group(1), cm.group(2), ' '.join(es)))
            return ' | '.join(out)
        def tails(txt):
            out = []
            for cm in re.finditer(r'<<(\w+), (\d)>> :> \{(.*?)\}', txt):
                if cm.group(3).strip():
                    xs = ['%s[stop %sd,since %s]' % g for g in re.findall(r'\[typ \|-> "(.)", su \|-> (\d+), sa \|-> (\d+)\]', cm.group(3))]
                    out.append('%s.D%s:%s' % (cm.group(1), cm.group(2), ','.join(xs)))
            return ' '.join(out)
        lp = re.search(r'on \|-> (\w+), pt \|-> (\d+), at \|-> (\d+), tn \|-> (\w+)', v.get('lp', ''))
        lps = '' if not lp or lp.group(1) == 'FALSE' else ' prov(ptAge=%s,at=%s%s)' % (lp.group(2), lp.group(3), ',TAINT' if lp.group(4) == 'TRUE' else '')
        si = re.search(r'age \|-> (\d+), st \|-> "(\w)", n \|-> (\d+), rec \|-> (\d+)', v.get('si', ''))
        sis = '' if not si or (si.group(2) == 'H' and si.group(4) == '2') else ' SI=%s(age %s,rec %s)' % (si.group(2), si.group(1), si.group(4))
        t = tails(v.get('tail', ''))
        def fn(txt):
            return ','.join('%s=%s' % (a, b) for a, b in re.findall(r'(s\d+) :> (\w+)', txt))
        pv = fn(v.get('pvAge', '')); sx = fn(v.get('shEx', '')); ss = fn(v.get('stallS', '')); sa_ = fn(v.get('shAl', ''))
        extra = ''
        if re.search(r'=([2-9]|\d\d)', pv): extra += ' pvAge[%s]' % pv
        if 'TRUE' in sx: extra += ' shardExited[%s]' % sx + ' stallS[%s]' % ss
        elif re.search(r'=([2-9]|\d\d)', pv): extra += ' stallS[%s]' % ss
        if re.search(r'=[1-9]', sa_): extra += ' shAlive[%s]' % sa_
        rows.append('day %3d ph%s | %s%s | live=%s alive=%s%s%s cold=%s streak=%s hot=%s stall=%s%s%s%s%s' % (
            int(num) - 1, v.get('phase'), ents(v.get('ring', '')), (' | vo: ' + t) if t else '', v.get('liveAge'), v.get('aliveAge'),
            ' wq' if v.get('wq') == 'TRUE' else '', lps, v.get('coldRem'), v.get('streakRem'), 'F' if v.get('hotFull') == 'TRUE' else 'e',
            v.get('stall'), sis, (' budget=' + v['budget']) if v.get('budget', '0') != '0' else '',
            ' NMDEAD' if v.get('nmDead') == 'TRUE' else '', ' EXITED' if v.get('exited') == 'TRUE' else '') + (' BADCONF' if v.get('badConf') == 'TRUE' else '') + extra)
    print('# state = values at the START of that day (ages already advanced); %d states' % len(rows))
    for r in (rows[-last:] if last else rows): print(r)
if __name__ == '__main__': main()
