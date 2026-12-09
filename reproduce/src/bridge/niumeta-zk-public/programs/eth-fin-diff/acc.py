#!/usr/bin/env python3
"""Third, independent computation of the registry accumulator A v2 (P3-B §2.2) from a raw BeaconState.

Written from the spec text only (P3-B §2.2 / §2.2.1, consensus-specs SSZ / BLS12-381 serialisation); it
shares no code with either guest.  Used by the differential harness to (a) cross-check every
`prev_registry_accumulator` / `new_registry_accumulator` the two implementations output (P3-B §4.3 item 2,
"A must equal an independent tool's recomputation") and (b) identify which checkpoint a PV's A1 describes,
so that chained proofs can start from the previous proof's last view.

Usage: acc.py --state FILE --epoch E --root 0x..   -> prints JSON {epoch, root, n, R, T, table_root, A}
Simplifications (documented, not affecting honest mainnet data): the r-order subgroup check of §2.2.1 is
not performed (members' keys are already deposit-verified on Ethereum); x < p and on-curve are checked.
"""
import argparse, hashlib, json, mmap, os, struct
from multiprocessing import Pool

P = 0x1a0111ea397fe69a4b1ba7b6434bacd764774b84f38512bf6730d2a0f6b0f6241eabfffeb153ffffb9feffffffffaaab
VAL_SZ = 121
VALIDATORS_OFF_POS = 8 + 32 + 8 + 16 + 112 + 8192 * 32 * 2 + 4 + 72 + 4 + 8  # Electra/Fulu BeaconState
STATE_SLOT_POS = 8 + 32
SHARD = 1 << 16


def sha(b):
    return hashlib.sha256(b).digest()


def u64le32(x):
    return struct.pack('<Q', x) + b'\0' * 24


def decompress_g1(pk):
    flags = pk[0] >> 5
    if not flags & 4:
        raise ValueError('not compressed')
    if flags & 2:
        raise ValueError('infinity')
    x = int.from_bytes(bytes([pk[0] & 0x1f]) + pk[1:], 'big')
    if x >= P:
        raise ValueError('x >= p')
    y2 = (pow(x, 3, P) + 4) % P
    y = pow(y2, (P + 1) // 4, P)
    if y * y % P != y2:
        raise ValueError('not on curve')
    if bool(flags & 1) != (y > P - y):
        y = P - y
    return x, y


def chunk(args):
    path, off, lo, hi, epoch = args
    with open(path, 'rb') as f:
        mm = mmap.mmap(f.fileno(), 0, access=mmap.ACCESS_READ)
        roots, recs = [], []
        for i in range(lo, hi):
            v = mm[off + i * VAL_SZ: off + (i + 1) * VAL_SZ]
            pk, wc = v[0:48], v[48:80]
            eb, = struct.unpack_from('<Q', v, 80)
            sl = v[88]
            aee, ae, ee, we = struct.unpack_from('<QQQQ', v, 89)
            if sl not in (0, 1):
                raise ValueError(f'slashed byte {sl} at {i}')
            l = [sha(pk[:32] + pk[32:] + b'\0' * 16), wc, u64le32(eb), bytes([sl]) + b'\0' * 31,
                 u64le32(aee), u64le32(ae), u64le32(ee), u64le32(we)]
            a, b, c, d = sha(l[0] + l[1]), sha(l[2] + l[3]), sha(l[4] + l[5]), sha(l[6] + l[7])
            roots.append(sha(sha(a + b) + sha(c + d)))
            if ee > epoch:
                x, y = decompress_g1(pk)
                recs.append(struct.pack('>Q', i) + x.to_bytes(48, 'big') + y.to_bytes(48, 'big') +
                            struct.pack('>QQQ', eb, ae, ee) + bytes([sl]))
        return b''.join(roots), b''.join(recs)


ZERO = [b'\0' * 32]
for _ in range(64):
    ZERO.append(sha(ZERO[-1] + ZERO[-1]))


def merkleize_list(leaves, depth):
    layer = leaves
    for d in range(depth):
        if len(layer) % 2:
            layer = layer + [ZERO[d]]
        layer = [sha(layer[k] + layer[k + 1]) for k in range(0, len(layer), 2)]
        if not layer:
            layer = [ZERO[d + 1]]
    return layer[0] if layer else ZERO[depth]


def binary_root(leaves):
    m = 1
    while m < len(leaves):
        m *= 2
    layer = leaves + [b'\0' * 32] * (m - len(leaves))
    while len(layer) > 1:
        layer = [sha(layer[k] + layer[k + 1]) for k in range(0, len(layer), 2)]
    return layer[0]


def accumulator(path, epoch, root_hex, procs=16):
    with open(path, 'rb') as f:
        head = f.read(VALIDATORS_OFF_POS + 8)
    voff, boff = struct.unpack_from('<II', head, VALIDATORS_OFF_POS)
    state_slot, = struct.unpack_from('<Q', head, STATE_SLOT_POS)
    assert (boff - voff) % VAL_SZ == 0
    n = (boff - voff) // VAL_SZ
    step = 50000
    jobs = [(path, voff, lo, min(lo + step, n), epoch) for lo in range(0, n, step)]
    with Pool(procs) as pool:
        parts = pool.map(chunk, jobs)
    rb = b''.join(p[0] for p in parts)
    leaves = [rb[k:k + 32] for k in range(0, len(rb), 32)]
    R = sha(merkleize_list(leaves, 40) + struct.pack('<Q', n) + b'\0' * 24)
    recs = b''.join(p[1] for p in parts)
    T = len(recs) // 129
    assert T >= 1
    shards = []
    for s in range((T + SHARD - 1) // SHARD):
        cnt = min(SHARD, T - s * SHARD)
        shards.append(sha(b'NiuMeta_EthValTab_v1' + struct.pack('>II', s, cnt) +
                          recs[s * SHARD * 129:(s * SHARD + cnt) * 129]))
    troot = shards[0] if len(shards) == 1 else binary_root(shards)
    root = bytes.fromhex(root_hex[2:] if root_hex.startswith('0x') else root_hex)
    A = sha(b'NiuMeta_EthValAcc_v2' + struct.pack('>Q', n) + R + struct.pack('>Q', T) + troot +
            struct.pack('>Q', epoch) + root)
    return {'epoch': epoch, 'root': '0x' + root.hex(), 'state_slot': state_slot, 'n': n, 'R': R.hex(),
            'T': T, 'table_root': troot.hex(), 'A': A.hex()}


if __name__ == '__main__':
    ap = argparse.ArgumentParser()
    ap.add_argument('--state', required=True)
    ap.add_argument('--epoch', type=int, required=True)
    ap.add_argument('--root', required=True)
    ap.add_argument('-j', type=int, default=16)
    a = ap.parse_args()
    print(json.dumps(accumulator(a.state, a.epoch, a.root, a.j)))
