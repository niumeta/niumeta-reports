#!/usr/bin/env python3
"""规格 15 首页表与 §4 的数字。口径见 15 首页：每笔 3,069 B；每块固定 76,946 B（10 席）。"""
from math import comb
YEAR_S, BLOCKS = 31_536_000, 5_256_000
TX = 2706 + 33 + 330
FIX10 = 24262 + 52213 + 471
PER_SEAT = 2420
USABLE = 1.4e12
HOT_DAYS = 7
def fixed(seats): return FIX10 + (seats - 10) * PER_SEAT
def rate(tps, seats=10): return tps * TX + fixed(seats) / 6          # B/s
def phi(N, years, start=64):
    if N < start: return 1.0
    hot = min(1.0, 42 / N) * HOT_DAYS / 365 / years                  # 高度组 21 + 封段组 21
    return 4 / N + hot
def sustain(N, years, seats=10):
    return ((USABLE / years / YEAR_S) / phi(N, years) - fixed(seats) / 6) / TX
def tol(U):
    q, r = divmod(128, U); need, ops, cov = 97, 0, 0
    take = min(r, -(-need // (q + 1))); cov, ops = take * (q + 1), take
    if cov < need: ops += -(-(need - cov) // q)
    return ops - 1
def tail(n, p, t): return sum(comb(n, i) * p**i * (1 - p)**(n - i) for i in range(t, n + 1))
print("全存期每年 TB：", {tps: round(rate(tps) * YEAR_S / 1e12, 2) for tps in (0, 1, 5, 10, 100)})
print("空转写满年数（10 席）", round(USABLE / (rate(0) * YEAR_S), 2))
for N in (24, 50, 64, 100, 500, 1000, 10_000, 100_000):
    a1 = rate(1) * YEAR_S; a100 = rate(100) * YEAR_S
    y1 = a1 * (4 / N if N >= 64 else 1)
    first100 = a100 * phi(N, 1)
    print(f"N={N:>6} 占比={phi(N,1e9)*100:.4f}% 1笔/秒每年={y1/1e9:.2f}GB 100笔/秒首年={first100/1e9:.1f}GB "
          f"可持续 1年={sustain(N,1):.0f} 5年={sustain(N,5):.0f} 最坏容忍={tol(N) if 64<=N<=128 else '-'}")
print("最迟：到 0.8 / 1.4 TB 的月数")
for seats, tps in ((10, 1), (10, 5), (10, 10), (40, 1), (129, 1)):
    r = rate(tps, seats) * YEAR_S
    print(f"  {seats} 席 {tps} 笔/秒：每年 {r/1e12:.2f} TB，{0.8e12/r*12:.1f} / {1.4e12/r*12:.1f} 个月")
print("每段丢失概率（需同时失去 ≥97 列）：")
for U, n, t in ((64, 64, 49), (128, 128, 97)):
    for q in (1/3, 0.5):
        print(f"  U={U} 随机失效 {q:.2f}: {tail(n, q, t):.2e}")
print("每年至少丢一段（U≥128，7,300 段）：", {q: f"{1-(1-tail(128,q,97))**7300:.1e}" for q in (0.5, 0.55, 0.6)})
print("修复：每家年上行 GB =", {(U, B): round(0.2 * 128 * B / U / 1e9) for U, B in ((64, 1e12), (100, 2e12), (1000, 20e12))})

# ---- 哈希腿（10 的 H 成立之后）：每席签名 7,856 B（SLH-DSA-128s），盖章每签 64 + 7,856 ----
def fixed_hash(seats): return (62 + 7856 * seats) + (49 + 21 * (64 + 7856)) + 471
print("哈希腿：每块固定字节（10 席）", fixed_hash(10), "为平时的", round(fixed_hash(10) / fixed(10), 2), "倍")
print("席数 | 平时空转 TB/年 | 平时空盘到 1.4 TB（月） | 哈希腿空转 TB/年 | 哈希腿空盘到 1.4 TB（月） | 哈希腿 0.8→1.4 TB（月） | 哈希腿加 1 笔/秒到 1.4 TB（月）")
for seats in (10, 20, 40, 129):
    n = fixed(seats) * BLOCKS; h = fixed_hash(seats) * BLOCKS; h1 = h + TX * YEAR_S
    print(f"  {seats:>3} | {n/1e12:.2f} | {USABLE/n*12:.1f} | {h/1e12:.2f} | {USABLE/h*12:.1f} | {0.6e12/h*12:.1f} | {USABLE/h1*12:.1f}")
print("180 天按哈希腿速率写入 TB：", {s: round(fixed_hash(s) * BLOCKS / 1e12 * 180 / 365, 2) for s in (10, 40, 129)})
# 创世 24 家、盖章组 21、须 15 家在线：全网离线 k 家时一个高度抽得出在线组的概率
def p_group_ok(N, off, g=21, need=15):
    tot = comb(N, g); ok = 0
    for x in range(0, g + 1):                       # x = 组内离线数
        if g - x >= need and x <= off and g - x <= N - off: ok += comb(off, x) * comb(N - off, g - x)
    return ok / tot
print("24 家离线 k 家时单高度可成组概率：", {k: f"{p_group_ok(24, k)*100:.0f}%" for k in (6, 7, 8, 9, 10)})
