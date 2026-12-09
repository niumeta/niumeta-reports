#!/usr/bin/env python3
"""compact counterexample: trc.py <run> [var,var,...]  prints per state only the listed (default: all) variables that
CHANGED; consecutive states that differ only in `now` are folded.  Output is meant for traces/<name>.txt"""
import re, sys, os
H = os.path.dirname(os.path.abspath(__file__)); name = sys.argv[1]; only = sys.argv[2].split(',') if len(sys.argv) > 2 else None
t = open(f'{H}/runs/{name}/tlc.log').read()
hdr = [l for l in t.split('\n') if l.startswith('Error:')][:1]
parts = re.split(r'\nState (\d+): <([^>]*)>\n', t)[1:]
prev = {}; out = []; fold = 0
for i in range(0, len(parts), 3):
    num, act, body = parts[i], parts[i + 1].split(' line')[0], parts[i + 2].split('\n\n')[0]
    d = dict((m.group(1), re.sub(r'\s+', ' ', m.group(2))) for m in re.finditer(r'/\\ (\w+) = ((?:.|\n(?!/\\ ))*)', '\n' + body))
    ch = [(k, v) for k, v in d.items() if prev.get(k) != v and (only is None or k in only)]
    if prev and [k for k, _ in ch] in ([], ['now']): fold += 1; prev = d; last = d.get('now'); continue
    if fold: out.append(f'      ... {fold} step(s) in which only time passes (now -> {last})'); fold = 0
    out.append(f'{num:>3} {act:<18} ' + '  '.join(f'{k}={v}' for k, v in ch)); prev = d
if fold: out.append(f'      ... {fold} step(s) in which only time passes (now -> {last})')
print('\n'.join(hdr + out))
