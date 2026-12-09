# 两个反例，参数同 06：12 槽、924 把、每把 6 持有者、采用规则“全同且 ≥4 份”。
from prim import *; from itertools import combinations
import secrets
S=list(combinations(range(1,13),6)); rnd=lambda:secrets.randbelow(L-1)+1
s=[rnd() for _ in S]
inp=lambda x:b"NiuMeta_PepperT_In_v1\x01\x01\x00"+x
eq=lambda P,Q:enc(P)==enc(Q)
def msum(ps):
    R=ID
    for q in ps:R=add(R,q)
    return R
# ---------- 反例一：4 名恶意成员 + 2 名缺席，不需要量子机，取得 P(x)
BAD={1,2,3,4}; ABSENT={5,6}; tgt=S.index((1,2,3,4,5,6))
def requester(x,tamper):
    """诚实执行机：照 06.2.7/06.2.8 走第一轮，924 把都有采用值才把 u 发给成员"""
    P=H2G(inp(x)); r=rnd(); B=mul(r,P); zs=[]
    for a,h in enumerate(S):
        good=None; vals=[]
        for j in h:
            if j in ABSENT: continue
            if j in BAD and a==tgt and tamper: vals.append('bad')
            else: vals.append('good')
        assert len(vals)>=4 and len(set(vals))==1, (a,vals)      # 采用规则
        zs.append(mul(s[a]+(tamper if vals[0]=='bad' else 0),B)) # 恶意者回 s_a·B + δ·B，只用到 B 与自己的 s_a
    return enc(mul(pow(r,-1,L),msum(zs)))                        # 第二轮：每名成员都看到它
secret=b"P<UTO"+b"%07d"%secrets.randbelow(3000)                  # 用户证件号；演示用小枚举空间
delta=rnd()
u1=requester(secret,delta)      # 第一次：采用了被挪动的值；第二轮由恶意者故意答错使本次失败
u2=requester(secret,0)          # 用户重试
Prec=mul(pow(delta,-1,L),add(dec(u1),neg(dec(u2))))
print("恶意者由两次的 u 得到 P(x):",eq(Prec,H2G(inp(secret))))
tab={enc(H2G(inp(b"P<UTO%07d"%i))):i for i in range(3000)}       # 不含任何密钥的字典
print("离线反查证件号:",tab[enc(Prec)]==int(secret[5:]),"；恶意者不掌握的子钥数:",sum(1 for h in S if not BAD&set(h)))
# ---------- 补救核对：每个请求多送 1 个元素 Σρ_i·B_i + t·G，核 Z' = Σρ_i·Z_i + t·S（S = s·G 公开）
def checked(x,tamper):
    Spk=mul(sum(s),G); P=H2G(inp(x)); r,rho,t=rnd(),rnd(),rnd(); B=mul(r,P); B2=add(mul(rho,B),mul(t,G))
    k=sum(s)+tamper; Z,Z2=mul(k,B),mul(k,B2)
    return eq(Z2,add(mul(rho,Z),mul(t,Spk)))
print("加一个校验元素：诚实通过",checked(secret,0),"，挪动被抓",not checked(secret,delta))
# ---------- 反例二：盲化层每会话能得的求值数与 06.2.7 的 ⌊(12−c)b/(7−c)⌋ 不符（c = 0、b = 3：称 5，实得 18）
b=3;N=6*b; xs=[b"q%d"%i for i in range(N)]
# 标量域里验秩：槽 j 的第 k 个元素 = Σ_i λ_{jk,i}·P(x_i)
lam={(j,k):[rnd() for _ in range(N)] for j in range(1,13) for k in range(b)}
def inv_mat(M):
    n=len(M);A=[r[:]+[int(i==j) for j in range(n)] for i,r in enumerate(M)]
    for c in range(n):
        pv=next((i for i in range(c,n) if A[i][c]%L),None)
        if pv is None: return None
        A[c],A[pv]=A[pv],A[c];iv=pow(A[c][c],-1,L);A[c]=[v*iv%L for v in A[c]]
        for i in range(n):
            if i!=c and A[i][c]: f=A[i][c];A[i]=[(v-f*w)%L for v,w in zip(A[i],A[c])]
    return [r[n:] for r in A]
import random
full=0; Minv={}
for a,h in enumerate(S):
    m=inv_mat([lam[j,k] for j in h for k in range(b)]); full+= m is not None; Minv[a]=m
print("924 把子钥中，6 个持有者各 3 个元素即可解出全部 18 个输入的:",full)
# 实际群运算验一把子钥、两个输入
Ps=[H2G(inp(x)) for x in xs]; a=random.randrange(924); h=S[a]
resp=[mul(s[a],msum(mul(l,P) for l,P in zip(lam[j,k],Ps))) for j in h for k in range(b)]
for i in (0,17): print("  子钥",a,"输入",i,"解得 s_a·P(x_i):",eq(msum(mul(c,R) for c,R in zip(Minv[a][i],resp)),mul(s[a],Ps[i])))
