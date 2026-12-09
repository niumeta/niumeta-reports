#!/usr/bin/env python3
"""Compact a TLC counterexample of CoreV6 into one line per day.  usage: tr6.py <run> [first_day]"""
import sys, re, os
H = os.path.dirname(os.path.abspath(__file__))
s = open(os.path.join(H, 'runs', sys.argv[1], 'tlc.log')).read(); first = int(sys.argv[2]) if len(sys.argv) > 2 else 0
parts = re.split(r'\nState (\d+): <[^\n]*>\n', s)
for l in parts[0].split('\n'):
    if 'violated' in l: print('#', l)
print('# day: ring per chain act[0] act[1] act[2] = type+age[/su=days left/sa=days stood/kind H|J][!=banned] | vo zone | live=liveAge alive=aliveAge stall cold streak hbud')
def ent(txt):
    d = dict(re.findall(r'(\w+) \|-> ("?[\w-]+"?)', txt)); t = d.get('typ', '"-"').strip('"')
    if t == '-': return '-'
    x = t + d['age']
    if d.get('su', '0') != '0': x += '/su%s/sa%s' % (d['su'], d['sa']) + ('/' + d['hk'].strip('"') if d.get('hk', '"-"') != '"-"' else '')
    if d.get('ban') == 'TRUE': x += '!'
    return x
for i in range(1, len(parts) - 1, 2):
    num, body = int(parts[i]), parts[i + 1].split('\n\n')[0]
    v = {m.group(1): ' '.join(m.group(2).split()) for m in re.finditer(r'/\\ (\w+) = (.*?)(?=\n/\\ |\Z)', body, re.S)}
    if num - 1 < first: continue
    ring = []
    for cm in re.finditer(r'<<(\w+), (\d)>> :>\s*<<(.*?)>>(?= @@|\s*\)|$)', v.get('ring', '')):
        es = [ent(e) for e in re.findall(r'\[[^\]]*\]', cm.group(3))]
        if any(e not in ('-',) and not re.fullmatch(r'h\d+', e) for e in es) or cm.group(2) == '1': ring.append('%s.%s: %s' % (cm.group(1), cm.group(2), ' '.join(es)))
    tl = [ent(e).replace('0/', '/', 1) for e in re.findall(r'\[[^\]]*\]', v.get('tail', ''))]
    print('d%-3d %s | vo %s | live=%s alive=%s stall=%s cold=%s streak=%s hbud=%s%s' % (num - 1, ' ; '.join(ring), ' '.join(tl) or '-', v.get('liveAge'), v.get('aliveAge'),
          v.get('stall'), v.get('coldRem'), v.get('streakRem'), v.get('hbud'), ' EXITED' if v.get('exited') == 'TRUE' else ''))
