# 按 06 §3 文本独立重算，末尾才与规格正文 / vectors.json 比对
from prim import *; from itertools import combinations
import json,sys
fill=lambda t,n=32:H("NiuMeta_SpecFiller_v1",t.encode(),n)
u16=lambda x:struct.pack('<H',x);u32=lambda x:struct.pack('<I',x);u64=lambda x:struct.pack('<Q',x)
T="NiuMeta_PepperT_"; gh=fill("genesis_hash")
S=list(combinations(range(1,13),6)); A={i:[a for a,s in enumerate(S) if i in s] for i in range(1,13)}
pv=1
ros=H(T+"Roster_v1",b''.join(fill(f"kt-operator-{i}")+fill(f"kt-node-{i}") for i in range(1,13)))
sid=H(T+"Sid_v1",gh+u16(pv)+u32(1)+ros)
rho=lambda i,a:fill(f"kt-rho-{i}-{a}")
K=[H(T+"Seed_v1",sid+u16(a)+b''.join(rho(i,a) for i in S[a])) for a in range(924)]
ka=[H(T+"SubPrfA_v1",K[a]+u16(pv)+u16(a)) for a in range(924)]
kb=[H(T+"SubPrfB_v1",K[a]+u16(pv)+u16(a)) for a in range(924)]
def sc(a,d): return int.from_bytes(H(T+"SubBlind_v1",K[a]+u16(pv)+u16(a)+bytes([d]),64),'little')%L
chk=[H(T+"SubChk_v1",K[a]+u16(pv)+u16(a)) for a in range(924)]
c=[H(T+"Commit_v1",u16(pv)+u16(a)+chk[a]) for a in range(924)]
root=TREE(T+"CommitTree_v1",c)
ld=H(T+"CommitList_v1",u16(pv)+b'\1'+b''.join(c[a] for a in A[1]))
ack=H(T+"BackupAck_v1",fill("kt-ack-secret")+b'\1\1'+u16(pv)+ld)[:16]
sha3=lambda b:hashlib.sha3_256(b).hexdigest()
out={'roster':ros,'sid':sid,'rho10':rho(1,0),'d10':H(T+"RhoCommit_v1",sid+b'\1'+u16(0)+rho(1,0)),'k0':K[0],'k923':K[923],
 'c0':c[0],'c923':c[923],'root':root,'ld':ld,'ack':ack,'s01':sc(0,1).to_bytes(32,'little'),'s02':sc(0,2).to_bytes(32,'little'),'ka0':ka[0],'kb0':kb[0],'chk0':chk[0]}
got={k:v.hex() for k,v in out.items()}; got['allk']=sha3(b''.join(K))
def ev(d,x,k):
    i=b"NiuMeta_PepperT_In_v1"+bytes([d])+u16(pv)+x; P=H2G(i)
    r=int.from_bytes(fill(f"kt-blind-{k}",64),'little')%L; B=mul(r,P)
    Zs=[mul(sc(a,d),B) for a in range(924)]; Z=ID
    for z in Zs: Z=add(Z,z)
    u=enc(mul(pow(r,-1,L),Z)); W=Out(i,u); ctx=bytes([d])+u16(pv); t=0; vs=[]
    for a in range(924):
        m=b"NiuMeta_PepperT_Eval_v1"+u16(a)+ctx+u; assert len(m)==60
        v=int.from_bytes(hmac.new(ka[a],m,hashlib.sha256).digest(),'big')^int.from_bytes(hmac.new(kb[a],m,hashlib.sha3_256).digest(),'big'); vs.append(v.to_bytes(32,'big')); t^=v
    t=t.to_bytes(32,'big')
    return {'in':i.hex(),'r':r.to_bytes(32,'little').hex(),'P':enc(P).hex(),'B':enc(B).hex(),'Z0':enc(Zs[0]).hex(),'Zall':sha3(b''.join(map(enc,Zs))),'Z':enc(Z).hex(),'u':u.hex(),'W':W.hex(),'v0':vs[0].hex(),'vall':sha3(b''.join(vs)),'T':t.hex(),'F':hk(t,W,b"NiuMeta_PepperT_F_v1"+ctx).hex()}
import re
spec=open(sys.argv[1]).read(); vj=open(sys.argv[2]).read()
allv=dict(got)
if 1:
    f=[None,None]
    for k0 in range(0,3):
        e1=ev(1,b"kt-test-doc-1",k0)
        if e1['B'] in spec: f[0]=(k0,e1);break
    for k0 in range(0,4):
        e2=ev(2,b"kt-test-face-1",k0)
        if e2['B'] in spec: f[1]=(k0,e2);break
    print('盲化标号',f[0] and f[0][0],f[1] and f[1][0])
    for n,e in zip('DF',f):
        for k,v in e[1].items(): allv[n+k]=v
bad=0
for k,v in allv.items():
    s= v in spec or (v[:8]+'…'+v[-8:]) in spec; j=v in vj
    if not(s and j): bad+=1; print('不符',k,v,s,j)
print('函数向量共',len(allv),'项，不符',bad)
# 记录与长度：逐字段编码
cp=lambda n: bytes([n<<2]) if n<64 else struct.pack('<H',(n<<2)|1) if n<16384 else struct.pack('<I',(n<<2)|2)
z=bytes
env=lambda n:n+1120+16+3   # kem 封装体 + 标签 + 头（版本 1 + kem_id 2），头布局按 05
LEN={
'KtGenKeyV1':(1+32+1+1216,1250),'GenPart120':(1+32+1+1+1+len(cp(120))+120*32,3878),'GenPart102':(36+len(cp(102))+102*32,3302),
'Sent':(34+11*32,386),'Contrib':(35+210*32,6755),'ContribEnv':(env(6755),7894),'x132':(132*env(6755),1042008),
'hdr_doc':(1+32+2+1+1+1+32+1+50+2+8+32+1,164),'hdr_face':(1+32+2+1+1+1+32+1+69+2+8+32+1,183),
'req1':(env(32+32),1203),'req4':(env(32+128),1299),'resp1':(34+12+462*32+16,14846),'resp3':(46+3*462*32+16,44414),'resp4':(46+4*462*32+16,59198),
'frame4':(59198+2492,61690),'frame4hash':(59198+7928,67126),'vals':(3*2*12*462*32,1064448),'tot':(2*12*(44414+2492),1125744),'toth':(2*12*(44414+7928),1256208),
'Vote':(66,1+1+64),'Req':(1+1+32+1216,1250),'Deliv':(1+32+1+1+1+2+210*32,6758),'DelivEnv':(env(6758),7897),'Ready':(1+1+32+1216,1250),'EvalKey':(1+1+1216,1218),
'Dao12':(3+65*12,783),'Mark1':(1+1+3+1+4,10),'Mark2':(1+1+32+1+4,39),'Backup':(1+32+1+32+32+1+2+32+462*32,14917),'BackupEnv':(env(14917),16056),
'Seal':(1+32+1+32+12+1+2+462*32+16,14881),'Roster':(1+12*(32+32+8+32),1249),'Cand':(1+32+32+8+1,74),'Cand2':(74+64,138),'VoteRec':(1+2+4,7),'Tenure':(1+1+8,10),
'Version':(1+2+1+1+1+1+32+32+8+1+2+2,84),'Chunk':(1+2+1+2+120*32,3846),'ChunkL':(1+2+1+2+84*32,2694),'Chunks':(7*3846+2694,29616),'Win':(1+4+1,6),'Win2':(10,1+4+1+4),
'Stop8':(1+1+64,66),'State':(1+2+1+2+4+4+4+4,22),'Round':(1+32+2+4+1+8+6+12*32,438),'Tag':(32+2+4+2+32+3+32+1+1+32,141),'Acct':(33,1+32),'kind3':(2+32+32+32,98),
'E_out':(1+1+1+1+32+32+16+32+32+len(cp(201))+201+2486,2837),'E_outh':(150+201+7922,8273),'bind':(32+32+3+4+4+32*3+32+8+32+8,251)}
for k,(a,b) in LEN.items():
    if a!=b: print('长度不符',k,a,b)
print('长度共',len(LEN),'项')
kv=H("NiuMeta_Exec_KtVersions_v1",b'\1'+u16(1)+root); kv2=H("NiuMeta_Exec_KtVersions_v1",b'\2'+u16(1)+root+u16(2)+fill("kt-commit-root-2"))
tag,bk,ac,vf=[fill(t) for t in("kt-tag","kt-bucket","kt-account","kt-verifier")]
recs={'kv1':kv,'kv2':kv2,'kind3':u16(1)+kv+tag+bk,'acct':b'\1'+tag,'stop':b'\1\4'+u32(0)+b'\xff'*4,'stop2':b'\1\4'+u32(0)+u32(7000),'win':b'\1'+u32(5000)+b'\0','win2':b'\1'+u32(5000)+b'\1'+u32(5400+8760),
'mark1':b'\1\1UTO\1'+u32(0),'mark2':b'\1\2'+vf+b'\1'+u32(6000),'dao':b'\1\1\4\x0c'+fill("kt-operator-13")+fill("kt-node-13"),'tagrec':ac+u16(1)+u32(1000)+u16(0)+bk+b'UTO'+vf+b'\1\1'+bytes(32)}
for k,v in recs.items(): print('记录',k,v.hex() in vj)
