# Independent recomputation of 08 / 08a / 21 example vectors, written from spec text only.
import blake3, struct, itertools
def H(ctx, m, n=32): return blake3.blake3(m, derive_key_context=ctx).digest(length=n)
def B3(m): return blake3.blake3(m).digest()
def fill(label, n=32): return H("NiuMeta_SpecFiller_v1", label.encode(), n)
def u16(x): return struct.pack("<H", x)
def u32(x): return struct.pack("<I", x)
def u64(x): return struct.pack("<Q", x)
def compact(n):
    if n < 64: return bytes([n << 2])
    if n < 16384: return struct.pack("<H", (n << 2) | 1)
    if n < 2**30: return struct.pack("<I", (n << 2) | 2)
    raise ValueError
def vec(b): return compact(len(b)) + b
def mth(leaves):
    n = len(leaves)
    if n == 0: return bytes(32)
    if n == 1: return leaves[0]
    k = 1
    while k * 2 < n: k *= 2
    return B3(b"\x01" + mth(leaves[:k]) + mth(leaves[k:]))
def TREE(ctx, ds):
    return H(ctx, u32(len(ds)) + mth([B3(b"\x00" + d) for d in ds]))
def kd(alg, pk): return H("NiuMeta_KeyDigest_v1", u16(alg) + pk)
out = {}
G = fill("genesis_hash"); out["genesis"] = G.hex()
seats = sorted(fill(f"expert-{i}") for i in range(10))
bls = [fill(f"bls-pk-{i}", 48) for i in range(10)]
mld = [fill(f"mldsa-pk-{i}", 1312) for i in range(10)]
slh = [fill(f"slh-pk-{i}", 32) for i in range(10)]
leaves = [seats[i] + bls[i] + u32(0) + kd(0x0101, mld[i]) + kd(0x0201, slh[i]) for i in range(10)]
assert all(len(l) == 148 for l in leaves)
out["members_root"] = TREE("NiuMeta_Cert_Members_v1", leaves).hex()
att = fill("block-id"); shard = 0; height = 1000; view = 2
def vote_msg(dom): return B3(dom + G + bytes([shard]) + u64(height) + u64(view) + att)
vc = vote_msg(b"NiuMeta_ConsensusVote_v2"); vp = vote_msg(b"NiuMeta_ConsensusPrevote_v1")
assert len(b"NiuMeta_ConsensusVote_v2") + 81 == 105 and len(b"NiuMeta_ConsensusPrevote_v1") + 81 == 108
out["commit vote_msg"] = vc.hex(); out["prevote vote_msg"] = vp.hex()
signers = range(7)
bitmap = bytearray(17)
for s in signers: bitmap[s // 8] |= 1 << (s % 8)
res = {}
for scheme, alg, pks, lab, k2 in ((0x0101, 0x0101, mld, "pq-sig", 2420), (0x0201, 0x0201, slh, "slh-sig", 7856)):
    Mc = u16(scheme) + seats[0] + u32(0) + kd(alg, pks[0]) + vc
    assert len(Mc) == 102
    sigs = [fill(f"{lab}-{i}", k2) for i in signers]
    ll = [bytes([i]) + u32(0) + kd(alg, pks[i]) + sigs[i] for i in signers]
    assert all(len(x) == 37 + k2 for x in ll)
    lr = TREE("NiuMeta_Cert_PqList_v1", ll)
    core = u16(scheme) + compact(145) + fill("bls-agg", 96) + bytes(bitmap) + lr
    assert len(core) == 149
    side = bytes([1, 1]) + u16(scheme) + bytes([shard]) + u64(height) + vc + bytes(bitmap) + b"".join(sigs)
    assert len(side) == 62 + k2 * 7
    pc = bytes([1]) + u64(height) + u64(view) + core
    assert len(pc) == 166
    res[scheme] = dict(Mc=B3(Mc).hex(), list_root=lr.hex(), core=B3(core).hex(), side=(len(side), B3(side).hex()), prevcommit=B3(pc).hex())
    if scheme == 0x0101:
        core101, side101, ll101, lr101 = core, side, ll, lr
out["certs"] = res
for sc in (0x1101, 0x1201):
    head = bytes([0xD3]) + u16(sc) + bytes([shard]) + u64(height) + att + u32(3) + fill("ring-root")
    assert len(head) == 80
    out[f"stamp_msg {sc:#x}"] = H("NiuMeta_Stamp_Msg_v3", G + head).hex()
# cert notice
lh = b"".join(B3(b"\x00" + l) for l in ll101)
notice = bytes([1, 1, shard]) + u64(height) + u64(view) + att + core101 + compact(7) + lh
out["notice"] = (len(notice), B3(notice).hex())
# archive unit: try variants for offsets
secs_items = [[fill("patch", 40)], [fill("body-0", 196), fill("body-1", 196)], [fill("wit-0", 2496), fill("wit-1", 2496)], [],
              [fill("res-0", 33), fill("res-1", 33)], ll101, []]
roots = [fill("state-root"), fill("tx-root"), fill("wit-root"), fill("att-root"), fill("res-root"), lr101, bytes(32)]
def unit(sec_off_abs, item_off_mode):
    hdr = b"NMAU" + bytes([1, shard]) + u64(height) + att + bytes([7])
    bodies = []
    for items in secs_items:
        offs = []; pos = 0
        for it in items:
            if item_off_mode == "rel_items": offs.append(pos)
            elif item_off_mode == "rel_section": offs.append(4 * len(items) + pos)
            pos += len(it)
        bodies.append(b"".join(u32(o) for o in offs) + b"".join(items))
    base = len(hdr) + 7 * 53
    ent = b""; off = base if sec_off_abs else 0
    for k, (items, body, root) in enumerate(zip(secs_items, bodies, roots)):
        ent += bytes([k + 1]) + u32(len(items)) + u64(off) + u64(len(body)) + root
        off += len(body)
    return hdr + ent + b"".join(bodies)
want_unit = "be9617b42ca868d5516fb1d6abc084d4048de8ba9f39ddd6203a8234eea4203f"
found = []
for a, m in itertools.product((True, False), ("rel_items", "rel_section")):
    u = unit(a, m)
    if B3(u).hex() == want_unit: found.append((a, m))
    U = u
out["unit variants matching"] = found; out["unit len"] = len(U)
for a, m in found:
    u = unit(a, m)
    for lf in (att,):
        fr = bytes([1, shard]) + u64(height) + lf + u32(len(u)) + u32(0) + vec(u)
        out["piece frame"] = (len(fr), B3(fr).hex())
# 08a
so = bytes([1]) + compact(10) + b"".join(seats)
out["seat order"] = (len(so), B3(so).hex())
pulse = bytes([2]) + u64(992) + fill("block-id") + fill("boot", 16)
out["pulse"] = (len(pulse), B3(pulse).hex())
# 21
P0 = seats[0]
x = fill("beacon-tail"); chain = {64: x}
for i in range(64, 0, -1):
    chain[i - 1] = H("NiuMeta_Beacon2_Step_v1", P0 + u32(0) + chain[i])
out["x_0"] = chain[0].hex(); out["x_1"] = chain[1].hex()
seed = {0: H("NiuMeta_Beacon2_Genesis_v1", G + bytes([shard]))}
contrib = {1: (1, chain[1]), 2: (0, bytes(32))}
for h in range(1, 6):
    tag, r = contrib.get(h - 3, (0, bytes(32))) if h > 3 else (0, bytes(32))
    seed[h] = H("NiuMeta_Beacon2_Seed_v1", seed[h - 1] + bytes([shard]) + u64(h) + bytes([tag]) + r)
for k in (0, 3, 4, 5): out[f"seed_{k}"] = seed[k].hex()
sc = sorted(range(10), key=lambda c: H("NiuMeta_Beacon2_Proposer_v1", seed[4] + bytes([shard]) + u64(5) + seats[c]))
out["order h5"] = sc; out["seat8 score"] = H("NiuMeta_Beacon2_Proposer_v1", seed[4] + bytes([shard]) + u64(5) + seats[8]).hex()
cand = sorted(fill(f"expert-{i}") for i in range(10, 15))
ps = sorted(range(5), key=lambda c: H("NiuMeta_Beacon2_Push_v1", seed[5] + bytes([shard]) + u64(5) + cand[c]))
out["push order"] = ps; out["push first score"] = H("NiuMeta_Beacon2_Push_v1", seed[5] + bytes([shard]) + u64(5) + cand[ps[0]]).hex()
out["q"] = H("NiuMeta_Beacon2_HdcChallenge_v1", seed[5] + bytes([shard]) + u64(1) + fill("guardian-0") + bytes([0])).hex()
out["y"] = H("NiuMeta_Beacon2_SelfDraw_v1", seed[5] + bytes([shard]) + u64(5) + u16(7) + seats[0] + chain[5]).hex()
for k, v in out.items(): print(k, v)
