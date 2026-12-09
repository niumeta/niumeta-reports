# 06 查重密钥与登记：向量、结构尺寸与记录示例（测试密钥，非生产）。函数向量自 06 V2.2.0 定稿，此后逐字节未变。
# 用法：python3 kt_vectors.py > vectors.json ；依赖 blake3（pip）、hashlib；r255.py 同目录。盲化层为 RFC 9497 OPRF(ristretto255, SHA-512) 基础模式。
import hashlib, hmac, json, itertools, sys
from math import comb
import blake3
import r255
N_SLOTS, HOLD, T_SEC, Q = 12, 6, 7, 4
def H(ctx, m, n=32): return blake3.blake3(m, derive_key_context=ctx).digest(length=n)
def b3(m): return blake3.blake3(m).digest()
def fill(tag, n=32): return H("NiuMeta_SpecFiller_v1", tag.encode(), n)
def u16(x): return x.to_bytes(2, 'little')
def u32(x): return x.to_bytes(4, 'little')
def tree(ctx, ds):
    n = len(ds)
    def mth(xs):
        if len(xs) == 1: return b3(b'\x00' + xs[0])
        k = 1
        while k * 2 < len(xs): k *= 2
        return b3(b'\x01' + mth(xs[:k]) + mth(xs[k:]))
    root = bytes(32) if n == 0 else mth(ds)
    return H(ctx, u32(n) + root)
SUBSETS = list(itertools.combinations(range(1, N_SLOTS + 1), HOLD))        # 字典序 = 下标 a
IDX = {s: a for a, s in enumerate(SUBSETS)}
A = {i: [a for a, s in enumerate(SUBSETS) if i in s] for i in range(1, N_SLOTS + 1)}
out = {}
# —— 自检：与 01 §3.8 的已公布值、RFC 9496 / 9497 的向量对照 ——
out["self_check"] = {
  "genesis_hash_matches_01": fill("genesis_hash").hex() == "05e2cb6816349c4b784f8346898be0dc4395c24d0765fb40c4a0c5aafab4db40",
  "empty_tree_matches_01": tree("NiuMeta_BatchTx_v1", []).hex() == "fd653cfa83ea102d827d88433250b91a08ffc23db89f0e29849b6add7dbf6fc1",
  "rfc9497_A_1_1_vector1": r255.self_test(),
}
# —— 组合事实 ——
def missing(k): return comb(N_SLOTS - k, HOLD)
out["combinatorics"] = {
  "subkeys": len(SUBSETS), "per_slot": len(A[1]),
  "shared_by_k_slots": {k: comb(N_SLOTS - k, HOLD - k) for k in range(2, 7)},
  "missing_for_k_slots": {k: missing(k) for k in range(1, 8)},
  "index_examples": {str(a): list(SUBSETS[a]) for a in (0, 1, 6, 7, 461, 462, 923)},
  "slot1_first_last": [A[1][0], A[1][-1]], "slot12_first_last": [A[12][0], A[12][-1]],
  "frame_needs_slots": T_SEC,
  "online_bound_b3": {c: ((N_SLOTS - c) * 3) // (T_SEC - c) for c in range(0, 7)},
}
# —— 生成 ——
genesis = fill("genesis_hash"); pv = 1; rnd = 1
operators = [fill("kt-operator-%d" % i) for i in range(1, 13)]
nodes = [fill("kt-node-%d" % i) for i in range(1, 13)]
roster_digest = H("NiuMeta_PepperT_Roster_v1", b"".join(o + n for o, n in zip(operators, nodes)))
sid = H("NiuMeta_PepperT_Sid_v1", genesis + u16(pv) + u32(rnd) + roster_digest)
def rho(i, a): return fill("kt-rho-%d-%d" % (i, a))
def d_commit(i, a): return H("NiuMeta_PepperT_RhoCommit_v1", sid + bytes([i]) + u16(a) + rho(i, a))
kappa = [H("NiuMeta_PepperT_Seed_v1", sid + u16(a) + b"".join(rho(i, a) for i in SUBSETS[a])) for a in range(len(SUBSETS))]
def k_a(a):  return H("NiuMeta_PepperT_SubPrfA_v1", kappa[a] + u16(pv) + u16(a))
def kp_a(a): return H("NiuMeta_PepperT_SubPrfB_v1", kappa[a] + u16(pv) + u16(a))
def s_a(a, dom): return int.from_bytes(H("NiuMeta_PepperT_SubBlind_v1", kappa[a] + u16(pv) + u16(a) + bytes([dom]), 64), 'little') % r255.L
def chk(a): return H("NiuMeta_PepperT_SubChk_v1", kappa[a] + u16(pv) + u16(a))
def c_a(a): return H("NiuMeta_PepperT_Commit_v1", u16(pv) + u16(a) + chk(a))
commits = [c_a(a) for a in range(len(SUBSETS))]
commit_root = tree("NiuMeta_PepperT_CommitTree_v1", commits)
def list_digest(i): return H("NiuMeta_PepperT_CommitList_v1", u16(pv) + bytes([i]) + b"".join(commits[a] for a in A[i]))
ack_secret = fill("kt-ack-secret")
ack = H("NiuMeta_PepperT_BackupAck_v1", ack_secret + bytes([1]) + bytes([1]) + u16(pv) + list_digest(1))[:16]
out["generation"] = {
  "genesis_hash": genesis.hex(), "pv": pv, "round": rnd,
  "operator_1": operators[0].hex(), "node_1": nodes[0].hex(),
  "roster_digest": roster_digest.hex(), "sid": sid.hex(),
  "rho_1_0": rho(1, 0).hex(), "d_1_0": d_commit(1, 0).hex(),
  "kappa_0": kappa[0].hex(), "kappa_923": kappa[923].hex(),
  "k_0": k_a(0).hex(), "kprime_0": kp_a(0).hex(),
  "s_0_dom1": s_a(0, 1).to_bytes(32, 'little').hex(), "s_0_dom2": s_a(0, 2).to_bytes(32, 'little').hex(),
  "chk_0": chk(0).hex(), "c_0": commits[0].hex(), "c_923": commits[923].hex(),
  "commit_root": commit_root.hex(),
  "commit_list_digest_slot1": list_digest(1).hex(),
  "backup_ack_slot1": ack.hex(),
  "sha3_256_of_all_kappa": hashlib.sha3_256(b"".join(kappa)).hexdigest(),
}
# —— 函数 F ——
def hmac3(key, msg): return hmac.new(key, msg, hashlib.sha3_256).digest()
def hmac2(key, msg): return hmac.new(key, msg, hashlib.sha256).digest()
def hkdf_sha256(salt, ikm, info, n=32):
    prk = hmac2(salt, ikm); t = b""; okm = b""; i = 1
    while len(okm) < n:
        t = hmac2(prk, t + info + bytes([i])); okm += t; i += 1
    return okm[:n]
assert hashlib.sha3_256().block_size == 136
def evaluate(dom, x, blind_tag):
    inp = b"NiuMeta_PepperT_In_v1" + bytes([dom]) + u16(pv) + x
    P = r255.hash_to_group(inp)
    r = int.from_bytes(fill(blind_tag, 64), 'little') % r255.L
    B = r255.mul(r, P); Benc = r255.encode(B)
    Zs = [r255.encode(r255.mul(s_a(a, dom), B)) for a in range(len(SUBSETS))]
    Z = r255.IDENT
    for z in Zs: Z = r255.add(Z, r255.decode(z))
    s_total = sum(s_a(a, dom) for a in range(len(SUBSETS))) % r255.L
    assert r255.encode(Z) == r255.encode(r255.mul(s_total, B))
    u = r255.encode(r255.mul(pow(r, r255.L - 2, r255.L), Z))
    assert u == r255.encode(r255.mul(s_total, P))
    W = r255.finalize(inp, u)
    ctx = bytes([dom]) + u16(pv)
    vs = []
    for a in range(len(SUBSETS)):
        m = b"NiuMeta_PepperT_Eval_v1" + u16(a) + ctx + u
        assert len(m) == 60
        vs.append(bytes(p ^ q for p, q in zip(hmac2(k_a(a), m), hmac3(kp_a(a), m))))
    T = bytes(32)
    for v in vs: T = bytes(p ^ q for p, q in zip(T, v))
    F = hkdf_sha256(T, W, b"NiuMeta_PepperT_F_v1" + ctx)
    return {"dom": dom, "x_hex": x.hex(), "input_hex": inp.hex(), "r": r.to_bytes(32, 'little').hex(),
            "P": r255.encode(P).hex(), "B": Benc.hex(), "Z_0": Zs[0].hex(), "Z_923": Zs[923].hex(),
            "sha3_256_of_all_Z": hashlib.sha3_256(b"".join(Zs)).hexdigest(), "Z": r255.encode(Z).hex(),
            "u": u.hex(), "W": W.hex(), "v_0": vs[0].hex(), "v_923": vs[923].hex(),
            "sha3_256_of_all_v": hashlib.sha3_256(b"".join(vs)).hexdigest(), "T": T.hex(), "F": F.hex()}
out["function"] = [evaluate(1, b"kt-test-doc-1", "kt-blind-1"), evaluate(2, b"kt-test-face-1", "kt-blind-2")]
# —— 标准一致性：把 RFC 9497 的私钥拆成 924 份相加，结果须等于单钥求值 ——
skS = int.from_bytes(bytes.fromhex('5ebcea5ee37023ccb9fc2d2019f9d7737be85591ae8652ffa9ef0f4d37063b0e'), 'little')
parts = [int.from_bytes(fill("kt-split-%d" % a, 64), 'little') % r255.L for a in range(923)]
parts.append((skS - sum(parts)) % r255.L)
Bv = r255.decode(bytes.fromhex('609a0ae68c15a3cf6903766461307e5c8bb2f95e7e6550e1ffa2dc99e412803c'))
Zsum = r255.IDENT
for sp in parts: Zsum = r255.add(Zsum, r255.mul(sp, Bv))
out["self_check"]["additive_split_equals_rfc_evaluation"] = r255.encode(Zsum).hex() == '7ec6578ae5120958eb2db1745758ff379e77cb64fe77b0b2d8cc917ea0869c7e'
# —— 尺寸（由 §3 的布局重算；另一条代码路径见 kt_check.py）——
ENV = 1139; PK = 1216     # kem_id 0x0001（X-Wing）：固定开销与公钥长
per = len(A[1]); shared = comb(N_SLOTS - 2, HOLD - 2)
def compact_len(n): return 1 if n < 64 else 2 if n < 16384 else 4
hdr_hcr = 1+32+2+1+1+1+32+1 + (1+32+16+1) + 2+8+32+1      # 含 origin_kind
hdr_face = 1+32+2+1+1+1+32+1 + (1+32+32+4) + 2+8+32+1
out["sizes"] = {
  # §3.3 生成
  "KtGenKeyV1": 1+32+1+PK, "KtGenPartV1_full(120 items)": 1+32+1+1+1+2+120*32, "KtGenPartV1_last(102 items)": 1+32+1+1+1+2+102*32,
  "KtGenSentV1": 1+32+1+11*32, "KtContribV1_plain": 1+32+1+1+shared*32, "KtContrib_envelope": 1+32+1+1+shared*32+ENV,
  "contrib_envelopes_total": 132*(1+32+1+1+shared*32+ENV),
  # §3.4 求值
  "KtEvalHeaderV1": {"hcr": hdr_hcr, "face": hdr_face},
  "eval_request_envelope(n_elem)": {n: 32+32*n+ENV for n in (1, 2, 3, 4)},
  "eval_response_body(n_elem)": {n: 1+32+1+12+n*per*32+16 for n in (1, 2, 3, 4)},
  "per_registration_response_bytes_3elem_2layers": 12*3*per*32*2,
  "resp_merkle_siblings_max(n_elem=4)": (4*per-1).bit_length(),
  # §3.6 取钥、就位、换人
  "KtReplaceVoteV1": 1+1+32+32, "KtKeyRequestV1": 1+1+32+PK,
  "KtKeyDeliveryV1_plain_1ver": 1+32+1+1+1+2+shared*32, "KtKeyDelivery_envelope_1ver": 1+32+1+1+1+2+shared*32+ENV,
  "KtSlotReadyV1": 1+1+32+PK, "KtEvalKeySetV1": 1+1+PK,
  # §3.7 治理执行动作
  "KtDaoRosterV1(k=1,k=12)": [1+1+compact_len(1)+1*65, 1+1+compact_len(12)+12*65], "KtRegMarkV1(class 1,2)": [1+1+3+1+4, 1+1+32+1+4],
  # §3.8 备份
  "KtBackupV1_plain_1ver": 1+32+1+32+32+1+(2+32+per*32), "KtBackup_envelope_1ver": 1+32+1+32+32+1+(2+32+per*32)+ENV,
  "KtLocalSealV1_1ver": 1+32+1+32+12+(1+2+per*32)+16,
  # §3.9 已提交记录
  "KtRosterV1": 1+12*(32+32+8+32), "KtEvalKeyV1": 1+PK, "KtCandV1": [1+32+32+8+1, 1+32+32+8+1+64], "KtVoteV1": 1+2+4,
  "KtTenureV1": 1+1+8, "KtVersionV1": 1+2+1+1+1+1+32+32+8+1+2+2,
  "KtCommitChunkV1": [1+2+1+2+120*32, 1+2+1+2+84*32], "commit_chunks_total": 7*(1+2+1+2+120*32)+(1+2+1+2+84*32),
  "KtWindowV1": [1+4+1, 1+4+1+4], "KtRegStopV1(k=1,k=8)": [1+compact_len(1)+8, 1+compact_len(8)+8*8],
  "KtFlowV1_fixed_and_per_requester": [1+4+4, 32+4+4], "KtStateV1": 1+2+1+2+4+4+4+4,
  "KtGenRoundV1": 1+32+2+4+1+8+3*2+12*32, "TagRecord": 32+2+4+2+32+3+32+1+1+32, "KtAcctRegV1": 1+32+2+1,
  # §3.10 登记写入
  "kind3_result": 2+32+32+32,
}
# —— 记录与治理载荷的逐字节示例（§3.7、§3.9、§3.10）——
import struct
def cpt(n):                                    # SCALE Compact，够本文用的两档
    return bytes([n << 2]) if n < 64 else struct.pack("<H", (n << 2) | 1)
D_H = 8760                                     # 弃用后期限 D = 365 天 = 8,760 活动纪元
tag, bucket, account = fill("kt-tag"), fill("kt-bucket"), fill("kt-account")
root2 = fill("kt-commit-root-2")
ktv1 = H("NiuMeta_Exec_KtVersions_v1", bytes([1]) + u16(1) + commit_root)
ktv2 = H("NiuMeta_Exec_KtVersions_v1", bytes([2]) + u16(1) + commit_root + u16(2) + root2)
kind3 = u16(pv) + ktv1 + tag + bucket
issuer = b"UTO"                                # ICAO 9303 的示例国家码
verifier = fill("kt-verifier")                  # 核验机构的 operator_id
def tag_rec(created_at, hold): return account + u16(pv) + u32(created_at) + u16(hold) + bucket + issuer + verifier + b"\x01\x01" + bytes(32)
def ver_rec(status, changed, window, eff_height=100):
    return b"\x01" + u16(pv) + bytes([N_SLOTS, T_SEC, Q, 2]) + sid + commit_root + struct.pack("<Q", eff_height) + bytes([status]) + u16(changed) + u16(window)
def win_rec(open_at, close_at=None): return b"\x01" + u32(open_at) + (b"\x00" if close_at is None else b"\x01" + u32(close_at))
def stop_rec(iv): return b"\x01" + cpt(len(iv)) + b"".join(u32(f) + u32(t) for f, t in iv)
OPEN = 0xFFFFFFFF
evalpk = [fill("kt-evalpk-%d" % i) for i in range(1, 13)]
roster = b"\x01" + b"".join(operators[i] + nodes[i] + struct.pack("<Q", 1) + evalpk[i] for i in range(11)) + bytes(104)
dao = b"\x01\x01" + cpt(1) + bytes([12]) + fill("kt-operator-13") + fill("kt-node-13")
mark1 = b"\x01\x01" + issuer + b"\x01" + u32(0)
mark2 = b"\x01\x02" + verifier + b"\x01" + u32(6000)
recs = {
  "kt_versions_1ver": ktv1.hex(), "commit_root_2": root2.hex(), "kt_versions_2ver": ktv2.hex(),
  "kind3_result": kind3.hex(),
  "tag": tag.hex(), "bucket_key": bucket.hex(), "account": account.hex(), "issuer": issuer.decode(), "verifier": verifier.hex(),
  "TagRecord_plain(created_at=1000)": tag_rec(1000, 0).hex(), "TagRecord_waiting(created_at=5100,hold=1)": tag_rec(5100, 1).hex(),
  "KtAcctRegV1": (b"\x01" + tag + u16(3) + b"\x05").hex(),
  "KtVersionV1_current": ver_rec(1, 0, 0).hex(), "KtVersionV1_deprecated(slots 3,7 exposed; window 1)": ver_rec(3, (1 << 2) | (1 << 6), 1).hex(),
  "KtWindowV1_open(open_at=5000)": win_rec(5000).hex(), "KtWindowV1_close_set(new version at 5400)": win_rec(5000, 5400 + D_H).hex(),
  "KtRegStopV1_open(from=0)": stop_rec([(0, OPEN)]).hex(), "KtRegStopV1_reopened(until=7000)": stop_rec([(0, 7000)]).hex(),
  "KtRosterV1_slot12_vacant_sha3_256": hashlib.sha3_256(roster).hexdigest(), "KtRosterV1_len": len(roster),
  "KtDaoRosterV1(deprecate, slot 12)": dao.hex(), "KtRegMarkV1(stop issuer UTO from 0)": mark1.hex(), "KtRegMarkV1(stop verifier from 6000)": mark2.hex(),
  "D_active_epochs": D_H,
}
assert len(kind3) == out["sizes"]["kind3_result"] and len(tag_rec(1, 0)) == out["sizes"]["TagRecord"]
assert len(ver_rec(1, 0, 0)) == out["sizes"]["KtVersionV1"] and len(roster) == out["sizes"]["KtRosterV1"]
assert [len(win_rec(1)), len(win_rec(1, 2))] == out["sizes"]["KtWindowV1"] and len(dao) == out["sizes"]["KtDaoRosterV1(k=1,k=12)"][0]
assert len(stop_rec([(0, OPEN)])) == out["sizes"]["KtRegStopV1(k=1,k=8)"][0] and [len(mark1), len(mark2)] == out["sizes"]["KtRegMarkV1(class 1,2)"]
out["records"] = recs
json.dump(out, sys.stdout, indent=1, sort_keys=False); print()
