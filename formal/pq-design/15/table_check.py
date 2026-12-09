#!/usr/bin/env python3
"""规格 15 §2 乙“分桶列表”重算的参考实现与不变量检查（15.2.16–15.2.17）。
成员 = (operator_key bytes, joined_epoch int)。每桶一张表：col -> [keys]。"""
import hashlib, random, sys
COLS, BUCKETS = 128, 16
def ordk(b, key): return hashlib.blake2b(bytes([b]) + key, digest_size=16).digest()   # 规格用 H("NiuMeta_ArchBucket_v1", …)，此处只需确定性

def recompute(prev, members, b):
    """prev: {col: [key,…]}；members: {key: joined_epoch}。返回新表。"""
    U = len(members)
    t = {c: [k for k in prev.get(c, []) if k in members] for c in range(COLS)}
    if U == 0: return t
    early = lambda k: (members[k], ordk(b, k))
    if U <= COLS:
        q, r = divmod(COLS, U)
        for c in range(COLS):                       # ⓪ 每列只留加入期最早者
            if len(t[c]) > 1: t[c] = [min(t[c], key=early)]
        seats = {k: sorted(c for c in range(COLS) if t[c] == [k]) for k in members}
        pool = [c for c in range(COLS) if not t[c]]
        for k in members:                           # ① 超过 q+1 者让出列号最大的
            while len(seats[k]) > q + 1:
                c = seats[k].pop(); t[c] = []; pool.append(c)
        top = [k for k in members if len(seats[k]) == q + 1]
        top.sort(key=lambda k: (-members[k], ordk(b, k)))        # ② 加入期晚者先让
        for k in top[:max(0, len(top) - r)]:
            c = seats[k].pop(); t[c] = []; pool.append(c)
        for c in sorted(pool):                      # ③ 分给席数最少者
            k = min(members, key=lambda k: (len(seats[k]), ordk(b, k)))          # 平局只看本桶次序，使各桶继任者不同
            t[c] = [k]; seats[k].append(c); seats[k].sort()
    else:
        first = {}
        for c in range(COLS):                       # ⓪ 每人只留列号最小的一席
            keep = []
            for k in t[c]:
                if k not in first: first[k] = c; keep.append(k)
            t[c] = keep
        for k in sorted((k for k in members if k not in first), key=early):   # ① 无席者入成员最少的列
            c = min(range(COLS), key=lambda c: (len(t[c]), c)); t[c].append(k); first[k] = c
        while True:                                 # ② 补空列
            empty = [c for c in range(COLS) if not t[c]]
            if not empty: break
            src = max(range(COLS), key=lambda c: (len(t[c]), -c))
            k = max(t[src], key=lambda k: (members[k], ordk(b, k)))
            t[src].remove(k); t[empty[0]].append(k)
    return t

def check(t, members):
    U = len(members)
    cnt = {k: 0 for k in members}
    for c in range(COLS):
        assert t[c], "空列"
        for k in t[c]: cnt[k] += 1
    if U <= COLS:
        q, r = divmod(COLS, U)
        assert all(len(t[c]) == 1 for c in range(COLS)), "U≤128 每列恰一人"
        assert all(v in (q, q + 1) for v in cnt.values()) and sum(v == q + 1 for v in cnt.values()) == (r if r else (U if q + 1 == q else 0) if False else r), "席数只取 q 或 q+1"
    else:
        assert all(v == 1 for v in cnt.values()), "U>128 每人恰一席"

def run(seed=1, steps=2400):
    rnd = random.Random(seed); epoch = 0; members = {}; tables = [dict() for _ in range(BUCKETS)]
    def join(n):
        nonlocal epoch
        for _ in range(n): members[rnd.randbytes(32)] = epoch
    join(64)
    worst_move = 0
    for step in range(steps):
        epoch += 1
        U = len(members)
        if rnd.random() < 0.5 and U > 24: 
            for k in rnd.sample(sorted(members), rnd.randint(1, min(8, U - 24))): del members[k]
        else: join(rnd.randint(1, 8))
        if step in (800, 1600): join(300)                      # 跨过 128 向上
        if step in (1200, 2000):                               # 跨过 128 向下
            for k in rnd.sample(sorted(members), max(0, len(members) - 100)): del members[k]
        for b in range(BUCKETS):
            tables[b] = recompute(tables[b], members, b); check(tables[b], members)
    print(f"seed {seed}: {steps} 步通过，末态 U = {len(members)}")

def crossings():
    for a, z in ((129, 128), (300, 100), (100, 129), (128, 129), (64, 63), (48, 200)):
        rnd = random.Random(a * 1000 + z); members = {rnd.randbytes(32): i for i in range(a)}
        t = recompute({}, members, 0); check(t, members)
        keys = sorted(members, key=lambda k: members[k])
        if z < a: members = {k: members[k] for k in keys[: z]}
        else: members.update({rnd.randbytes(32): a + i for i in range(z - a)})
        t = recompute(t, members, 0); check(t, members)
    print("跨界用例 129→128、300→100、100→129、128→129、64→63、48→200 通过")

def burden(U=64):
    """一家离开后，单个继任者须下载的历史比例（= 它新得列的桶数 ÷ 16）。"""
    rnd = random.Random(7); members = {rnd.randbytes(32): i for i in range(U)}
    tabs = [recompute({}, members, b) for b in range(BUCKETS)]
    out = []
    for leaver in rnd.sample(sorted(members), 8):
        m2 = {k: v for k, v in members.items() if k != leaver}
        gain = {}
        for b in range(BUCKETS):
            t2 = recompute(tabs[b], m2, b)
            for c in range(COLS):
                if tabs[b][c] == [leaver]: gain.setdefault(t2[c][0], set()).add(b)
        out.append(max(len(v) for v in gain.values()) / BUCKETS)       # 解码取数须下载所涉桶的全部段
    print(f"U = {U}：一家离开后，单个继任者解码取数须下载历史的 {min(out)*100:.0f}%–{max(out)*100:.0f}%")

if __name__ == "__main__":
    crossings()
    for U in (48, 64, 100, 128): burden(U)
    for s in (1, 2, 3): run(s)
