# 小状态机：取消标记 × 选民 × 核验机构 的自锁；按 06.2.21(6)、06.2.23、12.2.14 逐条取值，穷举
# 状态：verif = 各核验机构 (已成熟?, 被取消?)；voters = 各选民标签的核验机构（或 None = 无效）
from collections import deque
def run(nver,late,vote_reads_mark):
    # nver 家现成成熟；late = 之后还能不能新增成熟执行机（X 置位或名单定格后为 False）
    init=(tuple([0]*nver),tuple(0 for _ in range(3)),late)   # 3 名选民都由 0 号核验；cancel 位
    def valid(s,v): return s[0][v]==0
    def nvot(s): return sum(1 for v in s[1] if valid(s,v)) if vote_reads_mark else 3
    seen={init};q=deque([init]);edges={}
    while q:
        s=q.popleft();out=[]
        canc,vt,lt=s
        if nvot(s)>=2:   # 宪法类须 2/3；以有效选民数 ≥2 近似“还有人能表决”
            for i in range(len(canc)): out.append((canc[:i]+(1-canc[i],)+canc[i+1:],vt,lt))   # 取消 / 放开（放开后旧标签仍被取消）
        for k,v in enumerate(vt):
            for i,c in enumerate(canc):
                if c==0 and not(vt[k]==i): out.append((canc,vt[:k]+(i,)+vt[k+1:],lt))         # 换一家重登
        if lt and len(canc)<nver+1: out.append((canc+(0,),vt,lt))
        edges[s]=out
        for n in out:
            if n not in seen: seen.add(n);q.append(n)
    good={s for s in seen if nvot(s)>=2}
    ch=True
    while ch:
        ch=False
        for s in seen-good:
            if any(n in good for n in edges[s]): good.add(s);ch=True
    return len(seen),len(seen-good)
for a in [(1,False,True),(1,True,True),(2,False,True),(1,False,False)]: print("现成核验机构 %d 家，之后能新增=%s，投票读取消标记=%s → 状态 %d，走不出来的 %d"%(*a,*run(*a)))
