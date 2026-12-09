#!/usr/bin/env python3
"""Chained cross-proof differential replay (P3-B §2.1.5, §4.3 item 2 / §11.5 item 6).

Each proof after the first starts from the previous proof's last view: V_init := the checkpoint whose
A v2 equals the previous PV's new_registry_accumulator (identified with the third-party accumulator map
from acc.py, never from either implementation), C0 := previous C1.  Both implementations are run on every
step; the chain continues only while both accept with byte-identical PV.  Also checks the L3-side chain
conditions: prev_registry_accumulator == previous A1 and prev checkpoint == previous new checkpoint.

C1 scheduling: target C0 + cadence; when both implementations report ASSEMBLY_FAIL for a target (e.g. the
target's post-state is not in the snapshot, P3-M1 §10.7 item 5), the scheduler tries the next later C1,
then earlier ones, within C1 - C0 <= 16 (same policy as the implementations' own replays).
"""
import argparse, json, os, sys, time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from diffrun import run_case, decode_pv  # noqa: E402


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--dir', required=True)
    ap.add_argument('--amap', required=True)
    ap.add_argument('--sp1', required=True)
    ap.add_argument('--r0', required=True)
    ap.add_argument('--start-c0', type=int, required=True)
    ap.add_argument('--start-vinit', type=int, default=None, help='omit for rebind')
    ap.add_argument('--cadence', type=int, required=True)
    ap.add_argument('--limit', type=int, required=True, help='max C1')
    ap.add_argument('--name', required=True)
    ap.add_argument('--out', required=True)
    ap.add_argument('--exec-every', type=int, default=0, help='also run R0 --exec on every N-th table-mode step')
    ap.add_argument('--timeout', type=int, default=3600)
    ap.add_argument('--exec-timeout', type=int, default=7200)
    args = ap.parse_args()
    amap = {}

    def load_amap():
        for l in open(args.amap):
            if l.strip():
                r = json.loads(l)
                amap[r['A']] = r['epoch']
    load_amap()
    c0, vinit, step, prev = args.start_c0, args.start_vinit, 0, None
    with open(args.out, 'a') as fo:
        while c0 < args.limit:
            hi = min(c0 + 16, args.limit)
            tgt = min(c0 + args.cadence, hi)
            order = list(range(tgt, hi + 1)) + list(range(tgt - 1, c0, -1))
            res = None
            for c1 in order:
                case = dict(id=f'chain/{args.name}/{step}/{c0}-{c1}/v{vinit if vinit is not None else "rb"}',
                            dir=args.dir, c0=c0, c1=c1, vinit=vinit, chain=args.name, step=step,
                            r0_exec=bool(args.exec_every and vinit is not None and step % args.exec_every == 0))
                r = run_case(args, case)
                if r['verdict'] == 'AGREE' and r['sp1']['cls'] == 'ACCEPT':
                    pv = decode_pv(r['sp1']['val'])
                    for _ in range(120):  # third-party map may still be filling in (acc.py runs alongside)
                        if pv['new_registry_acc'] in amap:
                            break
                        time.sleep(30)
                        load_amap()
                    r['pv'] = pv
                    r['a1_epoch'] = amap.get(pv['new_registry_acc'])
                    r['a0_epoch'] = amap.get(pv['prev_registry_acc'])
                    if prev is not None:
                        r['link_ok'] = (pv['prev_registry_acc'] == prev['new_registry_acc'] and
                                        pv['prev_epoch'] == prev['new_epoch'] and pv['prev_root'] == prev['new_root'])
                    else:
                        r['link_ok'] = (pv['prev_registry_acc'] == '00' * 32) if vinit is None else \
                            (r['a0_epoch'] == vinit)
                fo.write(json.dumps(r) + '\n')
                fo.flush()
                print(f"{r['id']}: {r['verdict']} sp1={r['sp1']['cls']} r0={r['r0']['cls']} "
                      f"a1={r.get('a1_epoch')} link_ok={r.get('link_ok')}", file=sys.stderr, flush=True)
                if r['verdict'] == 'AGREE' and r['sp1']['cls'] == 'ASSEMBLY_FAIL':
                    continue  # try another C1
                res = r
                break
            if res is None or not (res['verdict'] == 'AGREE' and res['sp1']['cls'] == 'ACCEPT'):
                print(f'chain {args.name} stops at C0={c0}', file=sys.stderr)
                break
            if res['a1_epoch'] is None:
                print('A1 not in third-party accumulator map; stop', file=sys.stderr)
                break
            prev = res['pv']
            c0, vinit, step = res['c1'], res['a1_epoch'], step + 1


if __name__ == '__main__':
    main()
