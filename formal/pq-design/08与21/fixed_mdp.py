#!/usr/bin/env python3
"""换届写法乙（抽签定在固定时刻）下最优对手的长期收益：半马尔可夫决策，策略迭代（解线性方程，结果是精确最优）。只算闸这一条通道，种子理想。
129 席、门限 99、池 325。状态 = 抽签类（换出恶, 换入恶）与作恶在席 a。
能关闸：换出后诚实留席 < 99（少签），或本块提议者是自己人（少收，概率 a/129）。
关闸：到期 e+X 照换，或在 e+1 就放行；下一次抽签固定在 e+X+1、届时才知。
不关闸：下一次抽签在 e+1；P0(e+1) 是自己人（概率 a/129）时，作决定时已知其结果。
用法：fixed_mdp.py X；末列为按该策略仿真 200 万块的首次时刻"""
import sys, random, numpy as np
N, SE, TH = 325, 129, 99
X = int(sys.argv[1]) if len(sys.argv) > 1 else 16
TY = [(0, 0), (0, 1), (1, 0), (1, 1)]
def solve(A, rew):
    L = min(A, SE); n = 4 * (L + 1); r = [float(rew(x)) for x in range(L + 1)]
    pr = lambda a, j: ((a / SE) if TY[j][0] else 1 - a / SE) * ((A - a) / (N - SE) if TY[j][1] else 1 - (A - a) / (N - SE))
    I = lambda i, a: 4 * a + i
    U = np.zeros(n); g = 0.0; last = None
    while True:
        E = np.array([sum(pr(a, j) * U[I(j, a)] for j in range(4)) for a in range(L + 1)])
        M = np.zeros((n + 1, n + 1)); R = np.zeros(n + 1); pol = {}
        for a in range(L + 1):
            for i, (p, q) in enumerate(TY):
                s = I(i, a); M[s, s] += 1; b = a + q - p
                if not 0 <= b <= L: continue                                             # 概率为零的类
                can = 1.0 if SE - a - (0 if p else 1) < TH else a / SE; kn = a / SE
                def add(w, act, j=None):                                                 # act 0 当块换 1 到期换 2 下一块换
                    T = 1 if act == 0 else X + 1
                    R[s] += w * (r[b] if act == 0 else X * r[a] + r[b] if act == 1 else r[a] + X * r[b]); M[s, n] += w * T
                    if act == 0 and j is not None: M[s, I(j, b)] -= w
                    else:
                        for k in range(4): M[s, I(k, b)] -= w * pr(b, k)
                hv = [X * r[a] + r[b] - (X + 1) * g + E[b], r[a] + X * r[b] - (X + 1) * g + E[b]]; h = 1 if hv[0] >= hv[1] else 2; hb = max(hv)
                ac = h if hb > r[b] - g + E[b] + 1e-9 else 0; pol[s, None] = ac
                add((1 - kn) * can, ac); add((1 - kn) * (1 - can), 0)
                for j in range(4):
                    aj = h if hb > r[b] - g + U[I(j, b)] + 1e-9 else 0; pol[s, j] = aj; w = kn * pr(b, j)
                    if w: add(w * can, aj, j); add(w * (1 - can), 0, j)
        M[n, I(0, L // 3)] = 1; sol = np.linalg.solve(M, R); U, g = sol[:n], sol[n]
        if pol == last: return g, pol, L
        last = pol
def first(A, pol, L, lim, T=2_000_000):
    rnd = random.Random(5); a = round(A * SE / N); t = 0; draw = lambda a: TY.index((int(rnd.random() < a / SE), int(rnd.random() < (A - a) / (N - SE)))); i = draw(a)
    while t < T:
        p, q = TY[i]; b = a + q - p; can = SE - a - (0 if p else 1) < TH or rnd.random() < a / SE; j = draw(b); kn = rnd.random() < a / SE
        act = pol[4 * a + i, j if kn else None] if can else 0
        t += 1 if act == 0 else X + 1; a = b; i = j if act == 0 else draw(b)
        if a >= lim: return t
    return None
for s in (15, 20, 25, 30):
    A = int(s / 100 * N + .5); m = solve(A, lambda x: x)[0]; g43, pol, L = solve(A, lambda x: x >= 43); g69 = solve(A, lambda x: x >= 69)[0]
    print(f"乙 X={X} 占池 {s}%：平均席数至多 {m:.1f}  >=43 至多 {g43:.4f}  >=69 至多 {g69:.2e}  首次 >=43 于第 {first(A, pol, L, 43)} 块", flush=True)
