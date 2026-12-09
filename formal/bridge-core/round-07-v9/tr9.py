#!/usr/bin/env python3
"""compact trace printer: tr.py <run> [var,var,...]  (prints only non-default fields, or the listed ones)"""
import re, sys
name = sys.argv[1]; only = sys.argv[2].split(',') if len(sys.argv) > 2 else None
t = open(f'{__import__("os").path.dirname(__import__("os").path.abspath(__file__))}/runs/{name}/tlc.log').read()
sts = re.split(r'\nState \d+: <[^>]*>\n', t)[1:]
for i, s in enumerate(sts):
    body = s.split('\n\n')[0]
    d = dict((m.group(1), m.group(2).replace('\n', ' ')) for m in re.finditer(r'/\\ (\w+) = ((?:.|\n(?!/\\ ))*)', '\n' + body))
    if only: items = [(k, d.get(k, '?')) for k in only]
    else: items = [(k, v) for k, v in d.items() if v not in ('0', 'FALSE', '{}', '<<>>', '<< >>')]
    print(i, ' '.join(f'{k}={v}' for k, v in items))
