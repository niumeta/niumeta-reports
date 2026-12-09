#!/usr/bin/env python3
"""Materialise each implementation's documented raw-data input directory from a canonical snapshot.

Format conversion only: every API response is copied verbatim (JSON re-serialised, same value);
state SSZ files are symlinked. Layouts are taken from the implementations' status documents only:

  SP1 (P3-M1 §9.3):  OUT/sp1/raw/state_e<E>.ssz
                     OUT/sp1/aux/cp_<E>.json  {"epoch","root","header": <headers/{slot}.data.header.message>,
                                               "bootstrap": <bootstrap/{root} response>}
                     OUT/sp1/aux/committees_<E>.json
                     OUT/sp1/aux/blocks/<SLOT>.json   (empty slot -> {"missing": true})
  R0  (P3-M2 §B3.3): OUT/r0/state_e<E>.ssz, OUT/r0/committees_e<E>.json, OUT/r0/bootstrap_0x<root>.json,
                     OUT/r0/blocks/<SLOT>.json, OUT/r0/blocks/<SLOT>.hdr.json   (empty slot -> no file)

Every verbatim response (blocks, headers, committees, bootstraps) and every state is a symlink to the
canonical bytes, so both implementations read byte-identical API responses; only the SP1 cp_<E>.json wrapper
and the SP1 empty-slot marker are generated.  A canonical file missing (e.g. removed by a mutation) is not
materialised; a truncated one is linked as is.
"""
import argparse, json, os, shutil

SPE = 32


def rd(p):
    with open(p, 'rb') as f:
        return f.read()


def materialise(canon, out):
    idx = json.loads(rd(os.path.join(canon, 'index.json')))
    sp1, r0 = os.path.join(out, 'sp1'), os.path.join(out, 'r0')
    for d in (os.path.join(sp1, 'raw'), os.path.join(sp1, 'aux', 'blocks'), os.path.join(r0, 'blocks')):
        os.makedirs(d, exist_ok=True)

    def place(src, dsts):
        """Responses whose documented form is the verbatim API response: link to the canonical bytes."""
        tgt = os.path.realpath(src)
        for d in dsts:
            if os.path.lexists(d):
                os.remove(d)
            os.symlink(tgt, d)

    # states
    for f in os.listdir(os.path.join(canon, 'state')):
        e = f[:-4]
        src = os.path.join(canon, 'state', f)
        tgt = os.path.realpath(src) if os.path.islink(src) else os.path.abspath(src)
        for d in (os.path.join(sp1, 'raw', f'state_e{e}.ssz'), os.path.join(r0, f'state_e{e}.ssz')):
            if os.path.lexists(d):
                os.remove(d)
            os.symlink(tgt, d)
    # committees
    for f in os.listdir(os.path.join(canon, 'committees')):
        e = f[:-5]
        place(os.path.join(canon, 'committees', f),
              [os.path.join(sp1, 'aux', f'committees_{e}.json'), os.path.join(r0, f'committees_e{e}.json')])
    # blocks / headers
    empties = set(idx['empty_slots'])
    for f in os.listdir(os.path.join(canon, 'block')):
        s = f[:-5]
        place(os.path.join(canon, 'block', f),
              [os.path.join(sp1, 'aux', 'blocks', f'{s}.json'), os.path.join(r0, 'blocks', f'{s}.json')])
    for f in os.listdir(os.path.join(canon, 'header')):
        s = f[:-5]
        place(os.path.join(canon, 'header', f), [os.path.join(r0, 'blocks', f'{s}.hdr.json')])
    for s in empties:
        with open(os.path.join(sp1, 'aux', 'blocks', f'{s}.json'), 'w') as fo:
            fo.write('{"missing":true}')
    # bootstraps (R0: per root)
    for f in os.listdir(os.path.join(canon, 'bootstrap')):
        r = f[:-5]
        place(os.path.join(canon, 'bootstrap', f), [os.path.join(r0, f'bootstrap_{r}.json')])
    # SP1 checkpoint files
    for e, cp in idx['checkpoints'].items():
        hp = os.path.join(canon, 'header', f"{cp['block_slot']}.json")
        bp = os.path.join(canon, 'bootstrap', f"{cp['root']}.json")
        if not os.path.exists(hp):
            continue
        try:
            hj = json.loads(rd(hp))['data']
            hdr, root = hj['header']['message'], hj['root']  # root as served by the header response
        except Exception:
            continue  # unparsable header: no cp file (the R0 view sees the truncated hdr itself)
        bp = os.path.join(canon, 'bootstrap', f'{root}.json')
        o = {'epoch': int(e), 'root': root, 'header': hdr}
        o['bootstrap'] = None  # no bootstrap available for this root (P3-M1 data uses null as well)
        if os.path.exists(bp):
            try:
                o['bootstrap'] = json.loads(rd(bp))
            except Exception:
                o['bootstrap'] = None
        with open(os.path.join(sp1, 'aux', f'cp_{e}.json'), 'w') as fo:
            json.dump(o, fo, separators=(',', ':'))


def overlay(canon, out):
    """Make a symlink copy of the canonical snapshot that a mutation can edit file-by-file."""
    os.makedirs(out, exist_ok=True)
    for d in ('state', 'block', 'header', 'committees', 'bootstrap'):
        od = os.path.join(out, d)
        os.makedirs(od, exist_ok=True)
        for f in os.listdir(os.path.join(canon, d)):
            src = os.path.join(canon, d, f)
            os.symlink(os.path.realpath(src), os.path.join(od, f))
    shutil.copy(os.path.join(canon, 'index.json'), os.path.join(out, 'index.json'))


def own(p):
    """Replace a symlink in an overlay with a private copy (so it can be modified)."""
    if os.path.islink(p):
        t = os.path.realpath(p)
        os.remove(p)
        shutil.copy(t, p)


if __name__ == '__main__':
    ap = argparse.ArgumentParser()
    ap.add_argument('--canon', required=True)
    ap.add_argument('--out', required=True)
    a = ap.parse_args()
    materialise(a.canon, a.out)
