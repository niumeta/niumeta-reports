#!/usr/bin/env python3
"""08a §2.5、§6.5 的算表：各人数的门限；抽签本身（无任何偏置）使作恶席达到分叉人数的时间占比。"""
from math import comb
thr = lambda n: 99 if n >= 129 else min(-(-99*n//129), n - (n-1)//3)
print("== 各人数的门限")
for n in (4, 7, 10, 19, 22, 40, 70, 100, 127, 129):
    t, f = thr(n), (n-1)//3
    print(f"n={n} t={t} f={f} 能否决 {n-t+1} 能分叉 {2*t-n}")
hyp = lambda N, A, n, k: sum(comb(A, i)*comb(N-A, n-i) for i in range(k, min(A, n)+1) if n-i <= N-A) / comb(N, n)
print("== 抽签本身：作恶占池 → 在席 ≥ 分叉人数 的时间占比（超几何）")
for n, N in ((7, 19), (10, 22), (19, 31), (40, 52), (70, 105), (100, 150), (127, 200), (129, 325)):
    k = 2*thr(n)-n
    print(f"n={n} 池={N} 分叉须 {k} 席：", "  ".join(f"{s}% {100*hyp(N, round(s/100*N), n, k):.2g}%" for s in (10, 15, 20, 25, 30, 33)))
