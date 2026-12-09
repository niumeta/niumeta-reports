#!/usr/bin/env python3
"""08 §3.11、08a §3.5、21 §3.6 的示例值与各规格的尺寸表。依赖：pip 包 blake3。签名与公钥为填充字节，只核布局与哈希。"""
import blake3, struct
from math import comb
H  = lambda ctx, m: blake3.blake3(m, derive_key_context=ctx).digest()
Hx = lambda ctx, m, n: blake3.blake3(m, derive_key_context=ctx).digest(length=n)
b3 = lambda m: blake3.blake3(m).digest()
fill = lambda l, n=32: Hx("NiuMeta_SpecFiller_v1", l.encode(), n)
u8, u16, u32, u64 = (lambda f: (lambda x: struct.pack(f, x)))("<B"), (lambda x: struct.pack("<H", x)), (lambda x: struct.pack("<I", x)), (lambda x: struct.pack("<Q", x))
def mth(d):
    if not d: return bytes(32)
    if len(d) == 1: return b3(b"\0" + d[0])
    k = 1
    while k * 2 < len(d): k *= 2
    return b3(b"\1" + mth(d[:k]) + mth(d[k:]))
TREE = lambda ctx, d: H(ctx, u32(len(d)) + mth(d))
G = fill("genesis_hash"); assert G.hex().startswith("05e2cb68")
print("== 08")
P = sorted(fill(f"expert-{i}") for i in range(10))            # 第 i 席 = 升序后的第 i 个
kd = [H("NiuMeta_KeyDigest_v1", u16(0x0101) + fill(f"mldsa-pk-{i}", 1312)) for i in range(10)]
kh = [H("NiuMeta_KeyDigest_v1", u16(0x0201) + fill(f"slh-pk-{i}", 32)) for i in range(10)]
leaf = [P[i] + fill(f"bls-pk-{i}", 48) + u32(0) + kd[i] + kh[i] for i in range(10)]
print("成员叶", len(leaf[0]), "members_root", TREE("NiuMeta_Cert_Members_v1", leaf).hex())
sh, h, v, att = 0, 1000, 2, fill("block-id")
vm = b3(b"NiuMeta_ConsensusVote_v2" + G + u8(sh) + u64(h) + u64(v) + att)
pm = b3(b"NiuMeta_ConsensusPrevote_v1" + G + u8(sh) + u64(h) + u64(v) + att)
print("提交 vote_msg", vm.hex()); print("预投 vote_msg", pm.hex())
def cert(scheme, kdig, elen, tag):
    Mc = u16(scheme) + P[0] + u32(0) + kdig[0] + vm
    S = range(7); sig = [fill(f"{tag}-{i}", elen) for i in S]
    root = TREE("NiuMeta_Cert_PqList_v1", [u8(i) + u32(0) + kdig[i] + sig[i] for i in S])
    bm = bytearray(17)
    for i in S: bm[i // 8] |= 1 << (i % 8)
    core = u16(scheme) + struct.pack("<H", (145 << 2) | 1) + fill("bls-agg", 96) + bytes(bm) + root
    side = u8(1) + u8(1) + u16(scheme) + u8(sh) + u64(h) + vm + bytes(bm) + b"".join(sig)
    pc = u8(1) + u64(h) + u64(v) + core
    print(hex(scheme), "M_c", len(Mc), b3(Mc).hex()); print("  list_root", root.hex())
    print("  证书核", len(core), core[:4].hex(), b3(core).hex()); print("  侧车", len(side), b3(side).hex()); print("  PrevCommit", len(pc), b3(pc).hex())
cert(0x0101, kd, 2420, "pq-sig"); cert(0x0201, kh, 7856, "slh-sig")
head = lambda s: u8(0xD3) + u16(s) + u8(sh) + u64(h) + att + u32(3) + fill("ring-root")
for s in (0x1101, 0x1201): print("stamp_msg", hex(s), H("NiuMeta_Stamp_Msg_v3", G + head(s)).hex())
print("盖章核", len(head(0x1101)) + 4 + 32, "单签", len(head(0x1101)) + 36 + 2484, len(head(0x1101)) + 36 + 7920)
print("环成员叶", 1+32+4+32+32+32+32+4+1+32+4+2)
print("== 08 帧")
def core_of(scheme, kdig, elen, tag, msgs=7):
    S = range(msgs); lv = [u8(i) + u32(0) + kdig[i] + fill(f"{tag}-{i}", elen) for i in S]; bm = bytearray(17)
    for i in S: bm[i // 8] |= 1 << (i % 8)
    return u16(scheme) + struct.pack("<H", (145 << 2) | 1) + fill("bls-agg", 96) + bytes(bm) + TREE("NiuMeta_Cert_PqList_v1", lv), [b3(b"\0" + x) for x in lv], lv
cp = lambda n: bytes([n << 2]) if n < 64 else struct.pack("<H", (n << 2) | 1) if n < 16384 else struct.pack("<I", (n << 2) | 2)
vec = lambda b: cp(len(b)) + b
c0, lh, lv0 = core_of(0x0101, kd, 2420, "pq-sig")
notice = u8(1) + u8(1) + u8(sh) + u64(h) + u64(v) + att + c0 + cp(len(lh)) + b"".join(lh)
print("证书公告", len(notice), b3(notice).hex())
# 归档单元：两笔交易体、两份见证、一条补丁、两片结果叶、h-1 的 7 片列表叶，无附件、无盖章
def unit(height, bid, secs):
    off, ents, body = 0, b"", b""
    base = 47 + 53 * 7
    for k, items, root in secs:
        sec = b""; o = 0
        for it in items: sec += u32(o); o += len(it)
        sec += b"".join(items); ents += u8(k) + u32(len(items)) + u64(base + off) + u64(len(sec)) + root; off += len(sec); body += sec
    return b"NMAU" + u8(1) + u8(sh) + u64(height) + bid + u8(7) + ents + body
un = unit(h, att, [(1, [fill("patch", 40)], fill("state-root")), (2, [fill("body-0", 196), fill("body-1", 196)], fill("tx-root")), (3, [fill("wit-0", 2496), fill("wit-1", 2496)], fill("wit-root")),
   (4, [], fill("att-root")), (5, [fill("res-0", 33), fill("res-1", 33)], fill("res-root")), (6, lv0, c0[-32:]), (7, [], bytes(32))])
assert len(un) == 418 + 4 * (1 + 2 + 2 + 2 + 7) + 40 + 2 * 196 + 2 * 2496 + 2 * 33 + 7 * 2457
pc0 = u8(1) + u8(sh) + u64(h) + att + u32(len(un)) + u32(0) + vec(un[:1048576])
print("归档单元", len(un), b3(un).hex()); print("件帧", len(pc0), b3(pc0).hex())
print("== 08a")
order0 = u8(1) + cp(10) + b"".join(P); print("在席先后", len(order0), b3(order0).hex())
pulse = u8(2) + u64(992) + att + fill("boot", 16); print("脉冲载荷", len(pulse), b3(pulse).hex())
print("== 21")
step = lambda p, seq, x: H("NiuMeta_Beacon2_Step_v1", p + u32(seq) + x)
x = {64: fill("beacon-tail")}
for i in range(64, 0, -1): x[i-1] = step(P[0], 0, x[i])
print("x_0", x[0].hex()); print("x_1", x[1].hex())
sd = {0: H("NiuMeta_Beacon2_Genesis_v1", G + u8(0))}
con = {1: x[1]}                                                # 高度 1 由席 0 贡献；高度 2 记缺席
for k in range(1, 6):
    r = con.get(k-3); sd[k] = H("NiuMeta_Beacon2_Seed_v1", sd[k-1] + u8(0) + u64(k) + (u8(1) + r if r else u8(0) + bytes(32)))
for k in (0, 3, 4, 5): print(f"seed_{k}", sd[k].hex())
order = lambda s, hh: sorted(range(10), key=lambda i: H("NiuMeta_Beacon2_Proposer_v1", s + u8(0) + u64(hh) + P[i]))
print("高度 5 次序", order(sd[4], 5)); print("席", order(sd[4],5)[0], "得分", H("NiuMeta_Beacon2_Proposer_v1", sd[4]+u8(0)+u64(5)+P[order(sd[4],5)[0]]).hex())
q = H("NiuMeta_Beacon2_HdcChallenge_v1", sd[5] + u8(0) + u64(1) + fill("guardian-0") + u8(0))
print("抽查 q", q.hex())
R0 = sorted(fill(f"expert-{i}") for i in range(10, 15))
print("换入次序", sorted(range(5), key=lambda i: H("NiuMeta_Beacon2_Push_v1", sd[5] + u8(0) + u64(5) + R0[i])), "首名得分", min(H("NiuMeta_Beacon2_Push_v1", sd[5] + u8(0) + u64(5) + p) for p in R0).hex())
print("自抽 y", H("NiuMeta_Beacon2_SelfDraw_v1", sd[5] + u8(0) + u64(5) + u16(7) + P[0] + x[5]).hex())
print("盖章组键", H("NiuMeta_Beacon2_RingKey_v1", sd[5] + u8(0) + u64(5)).hex())
print("== 尺寸")
thr = lambda n: 99 if n >= 129 else min(-(-99*n//129), n - (n-1)//3)
for s, e in (("0x0101", 2420), ("0x0201", 7856), ("三腿", 10276)):
    for n in (7, 10, 127, 129):
        t = thr(n); vote = 148 + e; f = (n-1)//3
        print(s, "n", n, "t", t, "票", vote, "两轮每席 KB", round(2*(n-1)*vote/1e3,1), "Mbps", round(2*(n-1)*vote*8/6e6,2), "突发400ms Mbps", round((n-1)*vote*8/.4/1e6,1), "列表 t/全员", 62+e*t, 62+e*n,
              "年 GB", round((62+e*n)*5.256e6/1e9), "送21家 MB", round(21*(62+e*n)/1e6,2), "补给最坏 MB", round(f*(n-1)*e/1e6,2))
for s, e in (("0x1101", 2484), ("0x1201", 7920)):
    print(s, "盖章侧车 15/21", 49+e*15, 49+e*21, "年 GB", round((49+e*15)*5.256e6/1e9), round((49+e*21)*5.256e6/1e9), "单签", 116+e, "组内出站 10/129 席 KB", round((116+e)*10/1e3), round((116+e)*129/1e3))
for s, e in (("0x0101", 2420), ("0x0201", 7856)):
    for n in (10, 129):
        t = thr(n); body = 177 + 36 + (1 if n < 64 else 2) + 148*n + 150; hop = 62 + e*t + 32*(n-t) + 149 + body + 2000
        print(s, "手机每跳", n, hop, "日 MB", round(hop*14.4/1e6,2), "30 天 MB", round(hop*432/1e6,1), "2MiB 跳数", 2097152//hop)
tail = lambda n, p, k: sum(comb(n,i)*p**i*(1-p)**(n-i) for i in range(k, n+1))
for p in (.1, .2, .25, .3): print("盖章组 ≥15 恶", p, "%.2e" % tail(21,p,15), "每天", "%.2g" % (14400*tail(21,p,15)))
for a in (.163, .22, .278, .34): print("连续贡献者放大", a, round((1-a)/(1-2*a), 2))
print("3^-128 %.1e  3^-29 %.1e  3^-13 %.1e" % (3.0**-128, 3.0**-29, 3.0**-13))
for n in (10, 40, 129):
    for e, st in ((2420, 2484), (7856, 7920)):
        b = 62 + e*n + 49 + st*21 + 471; yr = b*5.256e6; print("每块固定", n, b, "年 TB %.2f" % (yr/1e12), "写满 1.4 TB 月 %.1f" % (1.4e12/yr*12), "0.8→1.4 月 %.1f" % (0.6e12/yr*12))
for n in range(4, 130): assert 2*thr(n) - n >= (n-1)//3 + 1
for off in (7, 8, 9, 10): print("24 家离线", off, "抽得出 15 家在线 %.0f%%" % (100*sum(comb(24-off, k)*comb(off, 21-k) for k in range(15, 22) if 0 <= 21-k <= off)/comb(24, 21)))
