#!/usr/bin/env python3
"""D-23 differential runner: drive both inbound-finality implementations through their frozen
third-party CLIs on the same spec-level job and compare outcomes.

Spec-level job (P3-B §5.4 w1/w2): mode (rebind | table with V_init epoch), C0 epoch, C1 epoch, network
params (mainnet; optionally L_max override for tests).  Mapping to the two CLIs:

  SP1 (P3-M1 §9.1): run-raw --aux D/sp1/aux --raw D/sp1/raw --params mainnet|lmax:N
                    --mode rebind|table:V_INIT --c0 C0 --c1 C1 --reimb-recipient R
                    exit 0 'PV <hex>' / 1 'REJECT ..' / 2 'ASSEMBLY_FAIL ..' / 64 usage
  R0  (P3-M2 §B3.3): pv --raw D/r0 --c0 C0 --c1 C1 [--vinit V_INIT] [--lmax N] [--exec] --reimb-recipient R
                    exit 0 'PV <hex>' / 2 'REJECT ..' / 3 'ASSEMBLY_FAIL ..' / 1 usage

PV = 434 B (P3-B V1.2.2 §3.1, feature 201): 402 B statement || 32 B reimb_recipient echoed verbatim from the
private input R (both CLIs: --reimb-recipient <64 hex>, default all-zero = volunteer). Every case passes the
same non-zero R to both sides (case field 'recipient', else --reimb-recipient); an ACCEPT whose PV[402..434] != R
is classified ERROR (echo contract broken), so AGREE additionally proves both guests echo R unchanged.

Outcome classes: ACCEPT(pv) / REJECT / ASSEMBLY_FAIL / ERROR (crash, timeout, unexpected output).
Verdict per case:
  AGREE            both ACCEPT with byte-identical PV, or both REJECT, or both ASSEMBLY_FAIL
  AGREE_NONACCEPT  both refuse to produce a PV but one says REJECT and the other ASSEMBLY_FAIL
                   (not a soundness disagreement; the split between assembler and guest is implementation-internal)
  DISAGREE         exactly one accepts, or both accept with different PV
  ERROR            any side ERROR
"""
import argparse, json, os, subprocess, sys, time
from concurrent.futures import ThreadPoolExecutor, as_completed

PV_FIELDS = [('version', 0, 1), ('gvr', 1, 32), ('prev_epoch', 33, 8), ('prev_root', 41, 32),
             ('new_epoch', 73, 8), ('new_root', 81, 32), ('exec_block_number', 113, 8),
             ('exec_block_hash', 121, 32), ('exec_state_root', 153, 32), ('att_set_commitment', 185, 32),
             ('fork_version', 217, 4), ('threshold_bps', 221, 2), ('participating', 223, 8),
             ('total_active', 231, 8), ('prev_registry_acc', 239, 32), ('new_registry_acc', 271, 32),
             ('new_beacon_state_root', 303, 32), ('new_cp_block_slot', 335, 8), ('net_params_digest', 343, 32),
             ('prev_fork_version', 375, 4), ('links_verified', 379, 4), ('max_lookahead_used', 383, 2),
             ('finality_rule', 385, 1), ('drift_inflow', 386, 8), ('drift_outflow', 394, 8),
             ('reimb_recipient', 402, 32)]
PV_LEN = 434
# Default recipient for differential runs: a fixed non-zero public test pattern (not a real account).
DEFAULT_RECIPIENT = bytes(range(0xC0, 0xE0)).hex()
INT_FIELDS = {'version', 'prev_epoch', 'new_epoch', 'exec_block_number', 'threshold_bps', 'participating',
              'total_active', 'new_cp_block_slot', 'links_verified', 'max_lookahead_used', 'finality_rule',
              'drift_inflow', 'drift_outflow'}


def decode_pv(h):
    b = bytes.fromhex(h)
    if len(b) != PV_LEN:
        return None
    return {k: (int.from_bytes(b[o:o + n], 'big') if k in INT_FIELDS else b[o:o + n].hex())
            for k, o, n in PV_FIELDS}


def classify(stdout, rc, codes, recipient=None):
    line = stdout.strip().splitlines()
    line = line[-1] if line else ''
    tok = line.split(' ', 1)[0]
    if tok == 'PV' and rc == codes['PV'] and len(line) == 3 + 2 * PV_LEN:
        if recipient is not None and line[3 + 2 * 402:].lower() != recipient.lower():
            return 'ERROR', f'recipient not echoed: {line[3 + 2 * 402:]}'
        return 'ACCEPT', line[3:]
    if tok == 'REJECT' and rc == codes['REJECT']:
        return 'REJECT', line[7:]
    if tok == 'ASSEMBLY_FAIL' and rc == codes['ASSEMBLY_FAIL']:
        return 'ASSEMBLY_FAIL', line[14:]
    return 'ERROR', f'rc={rc} out={line[:200]}'


SP1_CODES = {'PV': 0, 'REJECT': 1, 'ASSEMBLY_FAIL': 2}
R0_CODES = {'PV': 0, 'REJECT': 2, 'ASSEMBLY_FAIL': 3}


def cmd_sp1(bin_, case):
    d = case['dir']
    params = 'mainnet' if case.get('lmax') is None else f"lmax:{case['lmax']}"
    mode = 'rebind' if case['vinit'] is None else f"table:{case['vinit']}"
    return [bin_, 'run-raw', '--aux', f'{d}/sp1/aux', '--raw', f'{d}/sp1/raw', '--params', params,
            '--mode', mode, '--c0', str(case['c0']), '--c1', str(case['c1']), '--reimb-recipient', case['recipient']]


def cmd_r0(bin_, case, exec_=False):
    d = case['dir']
    c = [bin_, 'pv', '--raw', f'{d}/r0', '--c0', str(case['c0']), '--c1', str(case['c1'])]
    if case['vinit'] is not None:
        c += ['--vinit', str(case['vinit'])]
    if case.get('lmax') is not None:
        c += ['--lmax', str(case['lmax'])]
    if exec_:
        c += ['--exec']
    return c + ['--reimb-recipient', case['recipient']]


def run1(cmd, codes, timeout, wrap=None, recipient=None):
    full = ['nice', '-n', '19'] + (wrap or []) + cmd
    t0 = time.time()
    try:
        p = subprocess.run(full, capture_output=True, text=True, timeout=timeout)
        cls, val = classify(p.stdout, p.returncode, codes, recipient)
        err = p.stderr[-600:]
    except subprocess.TimeoutExpired:
        cls, val, err = 'ERROR', 'timeout', ''
    return {'cls': cls, 'val': val, 'secs': round(time.time() - t0, 1), 'stderr_tail': err}


def verdict(a, b):
    if 'ERROR' in (a['cls'], b['cls']):
        return 'ERROR'
    if a['cls'] == b['cls'] == 'ACCEPT':
        return 'AGREE' if a['val'] == b['val'] else 'DISAGREE'
    if 'ACCEPT' in (a['cls'], b['cls']):
        return 'DISAGREE'
    return 'AGREE' if a['cls'] == b['cls'] else 'AGREE_NONACCEPT'


def run_case(args, case):
    case = dict(case)
    case.setdefault('recipient', getattr(args, 'reimb_recipient', DEFAULT_RECIPIENT))
    rr = case['recipient']
    assert len(bytes.fromhex(rr)) == 32, 'recipient must be 64 hex'
    r = dict(case)
    r['sp1'] = run1(cmd_sp1(args.sp1, case), SP1_CODES, args.timeout, recipient=rr)
    r['r0'] = run1(cmd_r0(args.r0, case), R0_CODES, args.timeout, recipient=rr)
    if case.get('r0_exec'):
        r['r0_exec'] = run1(cmd_r0(args.r0, case, True), R0_CODES, args.exec_timeout,
                            ['systemd-run', '--user', '--scope', '-q', '-p', 'MemoryMax=40G', '-p', 'MemorySwapMax=0'],
                            recipient=rr)
    r['verdict'] = verdict(r['sp1'], r['r0'])
    if case.get('r0_exec'):
        r['exec_matches_native'] = (r['r0_exec']['cls'], r['r0_exec']['val']) == (r['r0']['cls'], r['r0']['val'])
    return r


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--cases', required=True, help='JSONL: {id, dir, c0, c1, vinit|null, lmax?, r0_exec?, ...}')
    ap.add_argument('--out', required=True, help='JSONL results (resumable: ids already present are skipped)')
    ap.add_argument('--sp1', required=True)
    ap.add_argument('--r0', required=True)
    ap.add_argument('-j', type=int, default=6)
    ap.add_argument('--timeout', type=int, default=1800)
    ap.add_argument('--exec-timeout', type=int, default=7200)
    ap.add_argument('--reimb-recipient', default=DEFAULT_RECIPIENT,
                    help='64 hex; passed to both CLIs, must be echoed at PV[402..434] (per-case field "recipient" overrides)')
    args = ap.parse_args()
    cases = [json.loads(l) for l in open(args.cases) if l.strip()]
    done = set()
    if os.path.exists(args.out):
        done = {json.loads(l)['id'] for l in open(args.out) if l.strip()}
    todo = [c for c in cases if c['id'] not in done]
    print(f'{len(todo)} to run ({len(done)} done)', file=sys.stderr)
    with ThreadPoolExecutor(args.j) as ex, open(args.out, 'a') as fo:
        futs = {ex.submit(run_case, args, c): c for c in todo}
        for f in as_completed(futs):
            r = f.result()
            fo.write(json.dumps(r) + '\n')
            fo.flush()
            print(f"{r['id']}: {r['verdict']} sp1={r['sp1']['cls']}({r['sp1']['secs']}s) "
                  f"r0={r['r0']['cls']}({r['r0']['secs']}s)", file=sys.stderr, flush=True)


if __name__ == '__main__':
    main()
