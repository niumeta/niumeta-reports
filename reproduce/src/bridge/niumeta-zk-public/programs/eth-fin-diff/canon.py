#!/usr/bin/env python3
"""Build the canonical raw-data snapshot (P3-B §5.5 R1) for the D-23 differential harness.

Third-party tool: knows only the documented raw-data formats of the two implementations
(P3-M1 §9.3, P3-M2 §B3.3) and the beacon API. It never reads either implementation's code.

Canonical layout (CANON):
  state/<E>.ssz            checkpoint post-state (symlink to the source file)
  block/<SLOT>.json        GET /eth/v2/beacon/blocks/{slot} response; absent file = empty slot
  header/<SLOT>.json       GET /eth/v1/beacon/headers/{slot} response (present iff block present)
  committees/<E>.json      GET /eth/v1/beacon/states/finalized/committees?epoch=E response
  bootstrap/<0xROOT>.json  GET /eth/v1/beacon/light_client/bootstrap/{root} response
  index.json               slot range, epochs with state, checkpoint roots

Sources (union; overlapping content is cross-checked for JSON / byte equality):
  --sp1 DIR  (aux/, raw/)   --r0 DIR (blocks/, committees_eE.json, bootstrap_*.json, state_eE.ssz) [repeatable]
Missing header responses are fetched from a public beacon API (--fetch URL) and checked against the block.
"""
import argparse, hashlib, json, os, sys, time, urllib.request
from concurrent.futures import ThreadPoolExecutor

SPE = 32


def jload(p):
    with open(p, 'rb') as f:
        b = f.read()
    return json.loads(b) if b.strip() else None


def jdump(p, o):
    tmp = p + '.tmp'
    with open(tmp, 'w') as f:
        json.dump(o, f, separators=(',', ':'))
    os.replace(tmp, p)


def content(o):
    """API response minus transport metadata (execution_optimistic / finalized flags)."""
    if isinstance(o, dict):
        return {k: v for k, v in o.items() if k not in ('execution_optimistic', 'finalized')}
    return o


def sha_file(p, n=1 << 20):
    h = hashlib.sha256()
    with open(p, 'rb') as f:
        while True:
            b = f.read(n)
            if not b:
                break
            h.update(b)
    return h.hexdigest()


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--out', required=True)
    ap.add_argument('--sp1', action='append', default=[])
    ap.add_argument('--r0', action='append', default=[])
    ap.add_argument('--fetch', default='https://ethereum-beacon-api.publicnode.com')
    ap.add_argument('--check-state-hash', action='store_true')
    a = ap.parse_args()
    out = a.out
    for d in ('state', 'block', 'header', 'committees', 'bootstrap'):
        os.makedirs(os.path.join(out, d), exist_ok=True)
    conflicts = []
    blocks, empties, headers, comms, boots, states = {}, set(), {}, {}, {}, {}

    def put(dct, k, v, what):
        if v is None:  # empty / truncated source file: treat as absent
            return
        if k in dct and content(dct[k]) != content(v):
            conflicts.append(f'{what} {k}')
        # response metadata ("finalized" flips once the slot finalises) is not content; keep finalized copy
        if k not in dct or (isinstance(v, dict) and v.get('finalized') and not dct[k].get('finalized')):
            dct[k] = v

    for d in a.sp1:
        aux, raw = os.path.join(d, 'aux'), os.path.join(d, 'raw')
        for f in os.listdir(os.path.join(aux, 'blocks')):
            s = int(f[:-5])
            o = jload(os.path.join(aux, 'blocks', f))
            if o.get('missing'):
                empties.add(s)
            else:
                put(blocks, s, o, 'block')
        for f in os.listdir(aux):
            if f.startswith('committees_'):
                put(comms, int(f[11:-5]), jload(os.path.join(aux, f)), 'committees')
            elif f.startswith('cp_'):
                cp = jload(os.path.join(aux, f))
                put(boots, cp['root'], cp['bootstrap'], 'bootstrap')
        for f in os.listdir(raw):
            if f.startswith('state_e') and f.endswith('.ssz'):
                p = os.path.realpath(os.path.join(raw, f))
                states.setdefault(int(f[7:-4]), []).append(p)
    for d in a.r0:
        bd = os.path.join(d, 'blocks')
        for f in os.listdir(bd):
            s = int(f.split('.')[0])
            if f.endswith('.hdr.json'):
                put(headers, s, jload(os.path.join(bd, f)), 'header')
            else:
                put(blocks, s, jload(os.path.join(bd, f)), 'block')
        for f in os.listdir(d):
            p = os.path.join(d, f)
            if f.startswith('committees_e'):
                put(comms, int(f[12:-5]), jload(p), 'committees')
            elif f.startswith('bootstrap_'):
                put(boots, f[10:-5], jload(p), 'bootstrap')
            elif f.startswith('state_e') and f.endswith('.ssz'):
                states.setdefault(int(f[7:-4]), []).append(os.path.realpath(p))
    bad_empty = sorted(s for s in empties if s in blocks)
    if bad_empty:
        conflicts.append(f'slots both empty and present: {bad_empty}')

    # fetch missing headers (re-use responses fetched by an earlier run of this tool)
    cache = os.path.join(out, 'header')
    for s in list(blocks):
        cp_ = os.path.join(cache, f'{s}.json')
        if s not in headers and os.path.exists(cp_):
            headers[s] = jload(cp_)
    need = sorted(s for s in blocks if s not in headers)
    def fetch(s):
        u = f'{a.fetch}/eth/v1/beacon/headers/{s}'
        req = urllib.request.Request(u, headers={'User-Agent': 'curl/8.5.0', 'Accept': 'application/json'})
        for i in range(5):
            try:
                with urllib.request.urlopen(req, timeout=60) as r:
                    return s, json.loads(r.read())
            except Exception:
                if i == 4:
                    raise
                time.sleep(2 + 2 * i)
    if need:
        print(f'fetching {len(need)} headers', file=sys.stderr)
        with ThreadPoolExecutor(4) as ex:
            for s, o in ex.map(fetch, need):
                headers[s] = o
                jdump(os.path.join(cache, f'{s}.json'), o)
    # header <-> block consistency and parent chain
    for s, b in blocks.items():
        hm = headers[s]['data']['header']['message']
        bm = b['data']['message']
        for k in ('slot', 'proposer_index', 'parent_root', 'state_root'):
            if hm[k] != bm[k]:
                conflicts.append(f'header/block mismatch slot {s} field {k}')
        if headers[s]['data']['header']['signature'] != b['data']['signature']:
            conflicts.append(f'header/block signature mismatch slot {s}')
    ss = sorted(blocks)
    for x, y in zip(ss, ss[1:]):
        if all((z in empties) for z in range(x + 1, y)) and \
                blocks[y]['data']['message']['parent_root'] != headers[x]['data']['root']:
            conflicts.append(f'parent chain broken {x}->{y}')
    # states: identical bytes across sources
    for e, ps in states.items():
        ps = sorted(set(ps))
        if len(ps) > 1:
            szs = {os.path.getsize(p) for p in ps}
            if len(szs) > 1 or (a.check_state_hash and len({sha_file(p) for p in ps}) > 1):
                conflicts.append(f'state {e} differs across sources')
    if conflicts:
        print('CONFLICTS:\n' + '\n'.join(conflicts), file=sys.stderr)
        sys.exit(1)
    for s, o in blocks.items():
        jdump(os.path.join(out, 'block', f'{s}.json'), o)
        jdump(os.path.join(out, 'header', f'{s}.json'), headers[s])
    for e, o in comms.items():
        jdump(os.path.join(out, 'committees', f'{e}.json'), o)
    for r, o in boots.items():
        jdump(os.path.join(out, 'bootstrap', f'{r}.json'), o)
    for e, ps in states.items():
        dst = os.path.join(out, 'state', f'{e}.ssz')
        if os.path.lexists(dst):
            os.remove(dst)
        os.symlink(sorted(set(ps))[0], dst)
    # checkpoint roots: block root at start_slot(E), or the latest earlier block (snapshot chain)
    known = set(blocks) | empties
    cps = {}
    for e in sorted({s // SPE for s in known}):
        s0 = e * SPE
        if s0 not in known:
            continue
        s = s0
        while s in empties:
            s -= 1
        if s in headers:
            cps[e] = {'root': headers[s]['data']['root'], 'block_slot': s}
    idx = {'slots': [min(known), max(known)], 'empty_slots': sorted(empties),
           'state_epochs': sorted(states), 'committee_epochs': sorted(comms),
           'checkpoints': {str(k): v for k, v in cps.items()}, 'bootstraps': sorted(boots)}
    jdump(os.path.join(out, 'index.json'), idx)
    print(json.dumps({'blocks': len(blocks), 'empties': len(empties), 'states': len(states),
                      'committees': len(comms), 'bootstraps': len(boots), 'checkpoints': len(cps)}))


if __name__ == '__main__':
    main()
