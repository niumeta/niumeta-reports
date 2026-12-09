import math
def f(n): return (n-1)//3
def t(n):
    if n < 4: return None
    if n == 129: return 99
    return min(math.ceil(99*n/129), n - f(n))
bad = [n for n in range(4,130) if 2*t(n)-n < f(n)+1]
print("2t-n>=f+1 violated at:", bad)
# n where veto (n-t+1) < fork (2t-n)
print("veto<fork:", [(n, n-t(n)+1, 2*t(n)-n) for n in range(4,130) if n-t(n)+1 < 2*t(n)-n][:10], "...")
print("t for 4..12:", [(n,t(n),f(n)) for n in range(4,13)])
print("n where t != n-f:", [n for n in range(4,130) if t(n) != n-f(n)])
