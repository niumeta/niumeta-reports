#!/usr/bin/env python3
"""API-response-level mutations of the canonical snapshot (P3-B §4.3 item 3, black-box).

Each mutation edits the canonical snapshot (one or a few API responses / state files), and both
implementations' input directories are then materialised from the mutated snapshot, so both see the same
mutated underlying data.  Expected outcomes are derived from the spec only:

  * attestation-level corruption (bad signature, wrong bits, wrong data, drop / duplicate): §5.5 R4 says the
    assembler drops any attestation that cannot pass §2.5 items 1-3 and deduplicates by leaf, so both must
    still ACCEPT (PV may differ from the baseline; both PV must be equal) or both fail to find a path.
  * state / header / bootstrap corruption with no consistent re-root possible: both must refuse
    (REJECT or ASSEMBLY_FAIL); neither may ACCEPT.
  * truncated files: both refuse (expected ASSEMBLY_FAIL).

Usage: mutate.py --canon CANON --work DIR --cases-out FILE
"""
import argparse, json, os, shutil, struct, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from materialize import materialise, overlay, own  # noqa: E402

SPE = 32
VALIDATORS_OFF_POS = 8 + 32 + 8 + 16 + 112 + 8192 * 32 * 2 + 4 + 72 + 4 + 8


def jl(p):
    with open(p) as f:
        return json.load(f)


def jw(p, o):
    own(p)
    with open(p, 'w') as f:
        json.dump(o, f, separators=(',', ':'))


def flip_hex(h, byte_index, mask=0x01):
    b = bytearray.fromhex(h[2:])
    b[byte_index] ^= mask
    return '0x' + b.hex()


def atts_of(o):
    return o['data']['message']['body']['attestations']


def find_att(cdir, epochs, src, tgt):
    """First (slot, k) with an attestation src->tgt in blocks of the given epochs."""
    for e in epochs:
        for s in range(e * SPE, (e + 1) * SPE):
            p = os.path.join(cdir, 'block', f'{s}.json')
            if not os.path.exists(p):
                continue
            for k, a in enumerate(atts_of(jl(p))):
                if int(a['data']['source']['epoch']) == src and int(a['data']['target']['epoch']) == tgt:
                    return s, k
    raise SystemExit(f'no attestation {src}->{tgt}')


def patch_validator(cdir, epoch, idx, field):
    """Patch one Validator field inside a state SSZ (private copy). No consistent re-root is possible."""
    p = os.path.join(cdir, 'state', f'{epoch}.ssz')
    own(p)
    with open(p, 'r+b') as f:
        f.seek(VALIDATORS_OFF_POS)
        voff, = struct.unpack('<I', f.read(4))
        base = voff + idx * 121
        if field == 'effective_balance':
            f.seek(base + 80); v, = struct.unpack('<Q', f.read(8)); f.seek(base + 80)
            f.write(struct.pack('<Q', v + 1_000_000_000))
        elif field == 'activation_epoch':
            f.seek(base + 97); f.write(struct.pack('<Q', 2 ** 64 - 1))
        elif field == 'exit_epoch':
            f.seek(base + 105); f.write(struct.pack('<Q', epoch + 1))
        elif field == 'slashed2':
            f.seek(base + 88); f.write(b'\x02')


def truncate(p):
    own(p)
    sz = os.path.getsize(p)
    with open(p, 'r+b') as f:
        f.truncate(sz // 2)


def truncate_state(cdir, epoch):
    p = os.path.join(cdir, 'state', f'{epoch}.ssz')
    t = os.path.realpath(p)
    os.remove(p)
    with open(t, 'rb') as fi, open(p, 'wb') as fo:
        fo.write(fi.read(os.path.getsize(t) // 2))


def build(canon, work, cases_out):
    idx = jl(os.path.join(canon, 'index.json'))
    cps = idx['checkpoints']
    # baselines: N = no view transfer, X = forced transfer to C0 at the first link (age 10 > A_VIEW)
    bases = {'N': dict(c0=488070, c1=488072, vinit=488068), 'X': dict(c0=488070, c1=488072, vinit=488061)}
    c0, c1 = 488070, 488072
    s_att, k_att = find_att(canon, [c0 + 1, c0 + 2], c0, c0 + 1)   # an attestation of link C0 -> C0+1
    s_att2, k_att2 = find_att(canon, [c1 + 1, c1 + 2], c1, c1 + 1)  # one of the finalising link C1 -> C1+1
    c1_slot, c1_root = cps[str(c1)]['block_slot'], cps[str(c1)]['root']
    nonckpt_slot = (c0 + 1) * SPE + 5

    def m_att(slot, k, fn):
        def f(d):
            p = os.path.join(d, 'block', f'{slot}.json')
            o = jl(p)
            fn(atts_of(o), k)
            jw(p, o)
        return f

    def sigflip(L, k):
        L[k]['signature'] = flip_hex(L[k]['signature'], 40)

    def sig_byte0(L, k):  # clear the compression flag -> undecodable signature encoding
        L[k]['signature'] = flip_hex(L[k]['signature'], 0, 0x80)

    def drop(L, k):
        del L[k]

    def dup(L, k):
        L.insert(k + 1, json.loads(json.dumps(L[k])))

    def aggclear(L, k):
        b = bytearray.fromhex(L[k]['aggregation_bits'][2:])
        for i, x in enumerate(b):
            if x:
                b[i] = x & (x - 1)
                break
        L[k]['aggregation_bits'] = '0x' + b.hex()

    def aggset(L, k):
        b = bytearray.fromhex(L[k]['aggregation_bits'][2:])
        for i, x in enumerate(b[:-1]):
            if x != 0xff:
                b[i] = x | ((~x) & (x + 1)) & 0xff
                break
        L[k]['aggregation_bits'] = '0x' + b.hex()

    def srcroot(L, k):
        L[k]['data']['source']['root'] = flip_hex(L[k]['data']['source']['root'], 31)

    def tgtroot(L, k):
        L[k]['data']['target']['root'] = flip_hex(L[k]['data']['target']['root'], 31)

    def slot_other_epoch(L, k):
        L[k]['data']['slot'] = str(int(L[k]['data']['slot']) + SPE)

    def index_one(L, k):
        L[k]['data']['index'] = '1'

    def all_sigflip_target(tgt):
        def f(d):
            for s in range(tgt * SPE, (tgt + 2) * SPE):
                p = os.path.join(d, 'block', f'{s}.json')
                if not os.path.exists(p):
                    continue
                o = jl(p)
                ch = False
                for a in atts_of(o):
                    if int(a['data']['target']['epoch']) == tgt:
                        a['signature'] = flip_hex(a['signature'], 40); ch = True
                if ch:
                    jw(p, o)
        return f

    def committee_swap(epoch):
        def f(d):
            p = os.path.join(d, 'committees', f'{epoch}.json')
            o = jl(p)
            v = o['data'][0]['validators']
            v[0], v[1] = v[1], v[0]
            jw(p, o)
        return f

    def committee_shift_all(epoch):  # every committee rotated by one -> every aggregate maps to wrong keys
        def f(d):
            p = os.path.join(d, 'committees', f'{epoch}.json')
            o = jl(p)
            for c in o['data']:
                c['validators'] = c['validators'][1:] + c['validators'][:1]
            jw(p, o)
        return f

    def rm(rel):
        def f(d):
            os.remove(os.path.join(d, rel))
        return f

    def boot(fn):
        def f(d):
            p = os.path.join(d, 'bootstrap', f'{c1_root}.json')
            o = jl(p)
            fn(o['data']['header'])
            jw(p, o)
        return f

    def hdr(fn, slot=c1_slot):
        def f(d):
            p = os.path.join(d, 'header', f'{slot}.json')
            o = jl(p)
            fn(o['data'])
            jw(p, o)
        return f

    def block_msg(fn, slot):
        def f(d):
            p = os.path.join(d, 'block', f'{slot}.json')
            o = jl(p)
            fn(o['data'])
            jw(p, o)
        return f

    def remove_block(slot):
        def f(d):
            os.remove(os.path.join(d, 'block', f'{slot}.json'))
            os.remove(os.path.join(d, 'header', f'{slot}.json'))
            ip = os.path.join(d, 'index.json')
            i = jl(ip)
            i['empty_slots'] = sorted(i['empty_slots'] + [slot])
            with open(ip, 'w') as fo:
                json.dump(i, fo)
        return f

    def bnum(h):
        h['execution']['block_number'] = str(int(h['execution']['block_number']) + 1)

    def estate(h):
        h['execution']['state_root'] = flip_hex(h['execution']['state_root'], 0)

    def ebranch(h):
        h['execution_branch'][0] = flip_hex(h['execution_branch'][0], 5)

    def bslot(h):  # bootstrap's beacon header slot no longer that of C1
        h['beacon']['slot'] = str(int(h['beacon']['slot']) + 1)

    MUT = {
        # attestation level (expected: both ACCEPT, equal PV; or both no path)
        'att_sigflip_link1': ['NX', m_att(s_att, k_att, sigflip)],
        'att_sigflag_link1': ['N', m_att(s_att, k_att, sig_byte0)],
        'att_sigflip_final': ['NX', m_att(s_att2, k_att2, sigflip)],
        'att_drop_link1': ['NX', m_att(s_att, k_att, drop)],
        'att_drop_final': ['N', m_att(s_att2, k_att2, drop)],
        'att_dup_link1': ['N', m_att(s_att, k_att, dup)],
        'att_aggclear_link1': ['N', m_att(s_att, k_att, aggclear)],
        'att_aggset_link1': ['N', m_att(s_att, k_att, aggset)],
        'att_srcroot_link1': ['N', m_att(s_att, k_att, srcroot)],
        'att_tgtroot_link1': ['N', m_att(s_att, k_att, tgtroot)],
        'att_slot_link1': ['N', m_att(s_att, k_att, slot_other_epoch)],
        'att_index1_link1': ['N', m_att(s_att, k_att, index_one)],
        'att_sigflip_all_target_c0p1': ['NX', all_sigflip_target(c0 + 1)],
        'att_sigflip_all_target_c1p1': ['N', all_sigflip_target(c1 + 1)],
        'committee_swap_c0p1': ['N', committee_swap(c0 + 1)],
        'committee_shift_c1p1': ['N', committee_shift_all(c1 + 1)],
        'committee_missing_c0p1': ['N', rm(f'committees/{c0 + 1}.json')],
        # bootstrap (C1 execution payload header / branch)
        'boot_blocknum': ['N', boot(bnum)],
        'boot_exec_state_root': ['N', boot(estate)],
        'boot_exec_branch': ['N', boot(ebranch)],
        'boot_beacon_slot': ['N', boot(bslot)],
        'boot_missing': ['N', rm(f'bootstrap/{c1_root}.json')],
        # headers / blocks
        'hdr_c1_state_root': ['N', hdr(lambda h: h['header']['message'].__setitem__(
            'state_root', flip_hex(h['header']['message']['state_root'], 0)))],
        'hdr_c1_body_root': ['N', hdr(lambda h: h['header']['message'].__setitem__(
            'body_root', flip_hex(h['header']['message']['body_root'], 0)))],
        'hdr_c1_root': ['N', hdr(lambda h: h.__setitem__('root', flip_hex(h['root'], 0)))],
        'block_parent_root_c0p1': ['N', block_msg(lambda m: m['message'].__setitem__(
            'parent_root', flip_hex(m['message']['parent_root'], 0)), nonckpt_slot)],
        'block_removed_c0p1': ['N', remove_block(nonckpt_slot)],
        # states (no consistent re-root possible)
        'state_vinit_balance': ['N', lambda d: patch_validator(d, 488068, 1000, 'effective_balance')],
        'state_vinit_slashed2': ['N', lambda d: patch_validator(d, 488068, 1000, 'slashed2')],
        'state_c1_activation': ['NX', lambda d: patch_validator(d, c1, 2_404_000, 'activation_epoch')],
        'state_xfer_target_exit': ['X', lambda d: patch_validator(d, c0, 1000, 'exit_epoch')],
        # truncations
        'trunc_state_c1': ['N', lambda d: truncate_state(d, c1)],
        'trunc_state_vinit': ['N', lambda d: truncate_state(d, 488068)],
        'trunc_block_link1': ['N', lambda d: truncate(os.path.join(d, 'block', f'{s_att}.json'))],
        'trunc_committees_c0p1': ['N', lambda d: truncate(os.path.join(d, 'committees', f'{c0 + 1}.json'))],
        'trunc_header_c1': ['N', lambda d: truncate(os.path.join(d, 'header', f'{c1_slot}.json'))],
        'trunc_bootstrap_c1': ['N', lambda d: truncate(os.path.join(d, 'bootstrap', f'{c1_root}.json'))],
    }
    cases = []
    for name, (which, fn) in MUT.items():
        cd = os.path.join(work, name, 'canon')
        md = os.path.join(work, name)
        if os.path.exists(md):
            shutil.rmtree(md)
        overlay(canon, cd)
        fn(cd)
        materialise(cd, md)
        for b in which:
            cases.append(dict(id=f'mut/{name}/{b}', dir=md, mutation=name, base=b, **bases[b]))
    for b, kw in bases.items():
        cases.append(dict(id=f'mut/_baseline/{b}', dir=os.path.join(work, '_baseline'), mutation='_baseline',
                          base=b, **kw))
    bd = os.path.join(work, '_baseline')
    if not os.path.exists(bd):
        materialise(canon, bd)
    with open(cases_out, 'w') as f:
        for c in cases:
            f.write(json.dumps(c) + '\n')
    print(f'{len(cases)} cases; link1 att at slot {s_att}#{k_att}, final att at slot {s_att2}#{k_att2}')


if __name__ == '__main__':
    ap = argparse.ArgumentParser()
    ap.add_argument('--canon', required=True)
    ap.add_argument('--work', required=True)
    ap.add_argument('--cases-out', required=True)
    a = ap.parse_args()
    build(a.canon, a.work, a.cases_out)
