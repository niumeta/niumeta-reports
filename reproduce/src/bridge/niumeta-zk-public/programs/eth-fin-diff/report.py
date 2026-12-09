#!/usr/bin/env python3
"""Summarise differential results: verdict counts, outcome-class matrix, every non-AGREE case, and the
third-party accumulator cross-check (prev / new registry accumulator vs acc.py) for accepted PVs."""
import argparse, collections, json, os, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from diffrun import decode_pv  # noqa: E402


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('results', nargs='+')
    ap.add_argument('--amap')
    a = ap.parse_args()
    amap = {}
    if a.amap:
        for l in open(a.amap):
            if l.strip():
                r = json.loads(l)
                amap[r['A']] = r['epoch']
    rows = [json.loads(l) for f in a.results for l in open(f) if l.strip()]
    v = collections.Counter(r['verdict'] for r in rows)
    m = collections.Counter((r['sp1']['cls'], r['r0']['cls']) for r in rows)
    print(f'cases {len(rows)}  verdicts {dict(v)}')
    print('class matrix (sp1, r0):', {f'{k[0]}/{k[1]}': n for k, n in sorted(m.items())})
    acc_bad, acc_n, xfer = [], 0, 0
    for r in rows:
        if r['verdict'] == 'AGREE' and r['sp1']['cls'] == 'ACCEPT':
            pv = decode_pv(r['sp1']['val'])
            if amap:
                acc_n += 1
                if r['vinit'] is None:
                    ok0 = pv['prev_registry_acc'] == '00' * 32
                else:
                    ok0 = amap.get(pv['prev_registry_acc']) == r['vinit']
                e1 = amap.get(pv['new_registry_acc'])
                if not ok0 or e1 is None:
                    acc_bad.append((r['id'], ok0, e1))
                elif e1 != (r['vinit'] if r['vinit'] is not None else r['c0']):
                    xfer += 1
    if amap:
        print(f'accumulator cross-check: {acc_n} accepted PVs, {len(acc_bad)} mismatches, '
              f'{xfer} with a view transfer (A1 != A0)')
        for x in acc_bad:
            print('  ACC MISMATCH', x)
    for r in rows:
        if r['verdict'] != 'AGREE':
            print(f"{r['verdict']}: {r['id']}  sp1={r['sp1']['cls']} {r['sp1']['val'][:90]!r}  "
                  f"r0={r['r0']['cls']} {r['r0']['val'][:90]!r}")
            if r['verdict'] == 'DISAGREE' and r['sp1']['cls'] == r['r0']['cls'] == 'ACCEPT':
                p, q = decode_pv(r['sp1']['val']), decode_pv(r['r0']['val'])
                print('   differing PV fields:', [k for k in p if p[k] != q[k]])


if __name__ == '__main__':
    main()
