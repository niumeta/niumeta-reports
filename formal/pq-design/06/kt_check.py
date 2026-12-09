# 06 向量与尺寸的第二条代码路径（不引用 kt_vectors.py / r255.py）。用法：python3 kt_check.py vectors.json；不符时退出码 1。
# 函数部分取自独立复核者的脚本：自写 BLAKE3、ristretto255（RFC 9496）、expand_message_xmd（RFC 9380）、RFC 9497。
# 尺寸部分不做算术：把 §3 每个结构按布局实际编码成字节后取长度。
import hashlib,hmac,struct,json,sys
from itertools import combinations
IV=[0x6A09E667,0xBB67AE85,0x3C6EF372,0xA54FF53A,0x510E527F,0x9B05688C,0x1F83D9AB,0x5BE0CD19]
PERM=[2,6,3,10,7,0,4,13,1,11,12,5,9,14,15,8]; M32=0xffffffff
def comp(cv,bw,ctr,bl,fl):
    v=list(cv)+IV[:4]+[ctr&M32,ctr>>32,bl,fl]; m=list(bw)
    def g(a,b,c,d,x,y):
        v[a]=(v[a]+v[b]+x)&M32; t=v[d]^v[a]; v[d]=(t>>16|t<<16)&M32
        v[c]=(v[c]+v[d])&M32; t=v[b]^v[c]; v[b]=(t>>12|t<<20)&M32
        v[a]=(v[a]+v[b]+y)&M32; t=v[d]^v[a]; v[d]=(t>>8|t<<24)&M32
        v[c]=(v[c]+v[d])&M32; t=v[b]^v[c]; v[b]=(t>>7|t<<25)&M32
    for r in range(7):
        g(0,4,8,12,m[0],m[1]);g(1,5,9,13,m[2],m[3]);g(2,6,10,14,m[4],m[5]);g(3,7,11,15,m[6],m[7])
        g(0,5,10,15,m[8],m[9]);g(1,6,11,12,m[10],m[11]);g(2,7,8,13,m[12],m[13]);g(3,4,9,14,m[14],m[15])
        m=[m[i] for i in PERM]
    return [v[i]^v[i+8] for i in range(8)]+[v[i+8]^cv[i] for i in range(8)]
W=lambda b:struct.unpack('<16I',b.ljust(64,b'\0'))
def chunk(key,data,ctr,fl):
    cv=key; n=max(1,(len(data)+63)//64)
    for i in range(n):
        b=data[64*i:64*i+64]; f=fl|(1 if i==0 else 0)|(2 if i==n-1 else 0)
        if i==n-1: return (cv,W(b),ctr,len(b),f)
        cv=comp(cv,W(b),ctr,64,f)[:8]
def node(key,data,ctr,fl):
    if len(data)<=1024: return chunk(key,data,ctr,fl)
    k=1024
    while k*2<len(data): k*=2
    l=comp(*node(key,data[:k],ctr,fl))[:8]; r=comp(*node(key,data[k:],ctr+k//1024,fl))[:8]
    return (key,tuple(l+r),0,64,fl|4)
def b3(data,n=32,key=IV,fl=0):
    o=node(key,data,0,fl); out=b''; i=0
    while len(out)<n:
        out+=struct.pack('<16I',*comp(o[0],o[1],i,o[3],o[4]|8)); i+=1
    return out[:n]
_ck={}
def H(ctx,m,n=32):
    if ctx not in _ck: _ck[ctx]=struct.unpack('<8I',b3(ctx.encode(),32,IV,32))
    return b3(m,n,list(_ck[ctx]),64)
assert b3(b'').hex()=='af1349b9f5f9a1a6a0404dea36dcc9499bcb25c9adc112b7cc9a93cae41f3262'
try:
    import blake3
    for L in (0,1,64,65,1024,1025,3000,40000):
        d=bytes(i%251 for i in range(L)); assert blake3.blake3(d).digest()==b3(d); assert blake3.blake3(d,derive_key_context='x y').digest(100)==H('x y',d,100)
    print('blake3 库对拍通过')
except ImportError: print('未装 blake3 库，跳过对拍')
u8=lambda x:bytes([x]); u16=lambda x:struct.pack('<H',x); u32=lambda x:struct.pack('<I',x)
def TREE(ctx,ds):
    def mth(l):
        if len(l)==1: return l[0]
        k=1
        while k*2<len(l): k*=2
        return b3(b'\1'+mth(l[:k])+mth(l[k:]))
    return H(ctx,u32(len(ds))+(mth([b3(b'\0'+d) for d in ds]) if ds else bytes(32)))
fill=lambda l,n=32:H('NiuMeta_SpecFiller_v1',l.encode(),n)
# ristretto255
p=2**255-19; L=2**252+27742317777372353535851937790883648493
D=(-121665*pow(121666,-1,p))%p; I=pow(2,(p-1)//4,p)
neg=lambda x:x&1
ab=lambda x:(p-x)%p if x&1 else x
def srt(u,v):
    r=u*pow(v,3,p)*pow(u*pow(v,7,p),(p-5)//8,p)%p; c=v*r*r%p
    ok=c==u%p; fl=c==(-u)%p; fi=c==(-u*I)%p
    if fl or fi: r=r*I%p
    return (ok or fl),ab(r)
def add(P,Q):
    X1,Y1,Z1,T1=P;X2,Y2,Z2,T2=Q
    A=(Y1-X1)*(Y2-X2)%p;B=(Y1+X1)*(Y2+X2)%p;C=2*D*T1*T2%p;E=2*Z1*Z2%p
    e=B-A;f=E-C;g=E+C;h=B+A
    return (e*f%p,g*h%p,f*g%p,e*h%p)
O=(0,1,1,0)
def mul(k,P):
    R=O
    for b in bin(k)[2:]:
        R=add(R,R)
        if b=='1': R=add(R,P)
    return R
IAD=srt(1,(-1-D)%p)[1]; SQADM1=srt((-D-1)%p*1,1)
def sqrt(x):
    ok,r=srt(x%p,1); assert ok; return r
SADM1=sqrt(-D-1) ; 
def enc(P):
    X,Y,Z,T=P
    u1=(Z+Y)*(Z-Y)%p;u2=X*Y%p
    _,inv=srt(1,u1*u2*u2%p); d1=inv*u1%p;d2=inv*u2%p; zi=d1*d2*T%p
    ix=X*I%p; iy=Y*I%p; ed=d1*IAD%p
    rot=neg(T*zi%p)
    x,y,di=(iy,ix,ed) if rot else (X,Y,d2)
    if neg(x*zi%p): y=(-y)%p
    return ab(di*(Z-y)%p).to_bytes(32,'little')
def elig(t):
    sq=25063068953384623474111414158702152701244531502492656460079210482610430750235
    assert sq*sq%p==(-D-1)%p or sq*sq%p==( (-1)*D-1)%p
    r=I*t*t%p; u=(r+1)*(1-D*D)%p; c=-1; v=(c-r*D)*(r+D)%p
    ok,s=srt(u,v); sp=(-ab(s*t%p))%p
    if not ok: s=sp; c=r
    N=(c*(r-1)*((D-1)**2)-v)%p
    w0=2*s*v%p; w1=N*sq%p; w2=(1-s*s)%p; w3=(1+s*s)%p
    return (w0*w3%p,w2*w1%p,w1*w3%p,w0*w2%p)
def h2g(b):
    f=lambda x:int.from_bytes(x,'little')%(2**255)%p
    return add(elig(f(b[:32])),elig(f(b[32:])))
CS=b'OPRFV1-'+b'\0'+b'-ristretto255-SHA512'
def xmd(msg,dst,n):
    d=dst+bytes([len(dst)]); b0=hashlib.sha512(bytes(128)+msg+n.to_bytes(2,'big')+b'\0'+d).digest()
    b=hashlib.sha512(b0+b'\1'+d).digest(); out=b; i=2
    while len(out)<n:
        b=hashlib.sha512(bytes(x^y for x,y in zip(b0,b))+bytes([i])+d).digest(); out+=b; i+=1
    return out[:n]
HG=lambda m:h2g(xmd(m,b'HashToGroup-'+CS,64))
Out=lambda i,u:hashlib.sha512(len(i).to_bytes(2,'big')+i+(32).to_bytes(2,'big')+u+b'Finalize').digest()
# RFC 9497 A.1.1.1
sk=int.from_bytes(bytes.fromhex('5ebcea5ee37023ccb9fc2d2019f9d7737be85591ae8652ffa9ef0f4d37063b0e'),'little')
bl=int.from_bytes(bytes.fromhex('64d37aed22a27f5191de1c1d69fadb899d8862b58eb4220029e036ec4c1f6706'),'little')
P0=HG(b'\0'); B0=mul(bl,P0); E0=mul(sk,B0); N0=enc(mul(pow(bl,-1,L),E0))
V=json.load(open(sys.argv[1])); bad=[]; n=0
def ck(name,got,exp):
    global n; n+=1
    if got!=exp: bad.append((name,got,exp))
r=V['self_check']['rfc9497_A_1_1_vector1']
ck('rfc B',enc(B0).hex(),'609a0ae68c15a3cf6903766461307e5c8bb2f95e7e6550e1ffa2dc99e412803c'); ck('rfc E',enc(E0).hex(),r['evaluated']); ck('rfc O',Out(b'\0',N0).hex(),r['output'])
SUB=list(combinations(range(1,13),6)); Ai=lambda i:[a for a,s in enumerate(SUB) if i in s]
pre='NiuMeta_PepperT_'; gh=fill('genesis_hash'); pv=1; g=V['generation']
ck('gh',gh.hex(),g['genesis_hash'])
op=[fill(f'kt-operator-{i}') for i in range(1,13)]; nd=[fill(f'kt-node-{i}') for i in range(1,13)]
ck('op1',op[0].hex(),g['operator_1']); ck('nd1',nd[0].hex(),g['node_1'])
rd=H(pre+'Roster_v1',b''.join(a+b for a,b in zip(op,nd))); ck('roster',rd.hex(),g['roster_digest'])
sid=H(pre+'Sid_v1',gh+u16(pv)+u32(1)+rd); ck('sid',sid.hex(),g['sid'])
rho=lambda i,a:fill(f'kt-rho-{i}-{a}')
ck('rho',rho(1,0).hex(),g['rho_1_0']); ck('d',H(pre+'RhoCommit_v1',sid+u8(1)+u16(0)+rho(1,0)).hex(),g['d_1_0'])
kap=[H(pre+'Seed_v1',sid+u16(a)+b''.join(rho(s,a) for s in SUB[a])) for a in range(924)]
ck('k0',kap[0].hex(),g['kappa_0']);ck('k923',kap[923].hex(),g['kappa_923']);ck('allk',hashlib.sha3_256(b''.join(kap)).hexdigest(),g['sha3_256_of_all_kappa'])
kk=lambda a:kap[a]+u16(pv)+u16(a)
ka=[H(pre+'SubPrfA_v1',kk(a)) for a in range(924)]; kb=[H(pre+'SubPrfB_v1',kk(a)) for a in range(924)]
ck('ka',ka[0].hex(),g['k_0']); ck('kb',kb[0].hex(),g['kprime_0'])
sc={d:[int.from_bytes(H(pre+'SubBlind_v1',kk(a)+u8(d),64),'little')%L for a in range(924)] for d in (1,2)}
for d in (1,2): ck('s',sc[d][0].to_bytes(32,'little').hex(),g[f's_0_dom{d}'])
chk=[H(pre+'SubChk_v1',kk(a)) for a in range(924)]; c=[H(pre+'Commit_v1',u16(pv)+u16(a)+chk[a]) for a in range(924)]
ck('chk',chk[0].hex(),g['chk_0']);ck('c0',c[0].hex(),g['c_0']);ck('c923',c[923].hex(),g['c_923']);ck('root',TREE(pre+'CommitTree_v1',c).hex(),g['commit_root'])
ld=H(pre+'CommitList_v1',u16(pv)+u8(1)+b''.join(c[a] for a in Ai(1))); ck('list',ld.hex(),g['commit_list_digest_slot1'])
ck('ack',H(pre+'BackupAck_v1',fill('kt-ack-secret')+u8(1)+u8(1)+u16(pv)+ld)[:16].hex(),g['backup_ack_slot1'])
for fi,f in enumerate(V['function']):
    d=f['dom']; x=bytes.fromhex(f['x_hex']); i=b'NiuMeta_PepperT_In_v1'+u8(d)+u16(pv)+x; ck('in',i.hex(),f['input_hex'])
    rr=None
    for lab in (f'kt-blind-{fi}',f'kt-blind-{d}',f'kt-blind-{fi+1}'):
        t=int.from_bytes(fill(lab,64),'little')%L
        if t.to_bytes(32,'little').hex()==f['r']: rr=t
    ck('r',rr is not None,True)
    if rr is None: rr=int.from_bytes(bytes.fromhex(f['r']),'little')
    P=HG(i); B=mul(rr,P); ck('P',enc(P).hex(),f['P']); ck('B',enc(B).hex(),f['B'])
    Z=O; al=b''
    for a in range(924):
        za=mul(sc[d][a],B); e=enc(za); al+=e; Z=add(Z,za)
        if a in (0,923): ck(f'Z{a}',e.hex(),f[f'Z_{a}'])
    ck('allZ',hashlib.sha3_256(al).hexdigest(),f['sha3_256_of_all_Z']); ck('Z',enc(Z).hex(),f['Z'])
    u=enc(mul(pow(rr,-1,L),Z)); ck('u',u.hex(),f['u']); Wv=Out(i,u); ck('W',Wv.hex(),f['W'])
    s=sum(sc[d])%L; assert enc(mul(s,P))==u
    ctx=u8(d)+u16(pv); T=0; al=b''
    for a in range(924):
        m=b'NiuMeta_PepperT_Eval_v1'+u16(a)+ctx+u; assert len(m)==60
        v=bytes(q^w for q,w in zip(hmac.new(ka[a],m,'sha256').digest(),hmac.new(kb[a],m,'sha3_256').digest())); al+=v; T^=int.from_bytes(v,'big')
        if a in (0,923): ck(f'v{a}',v.hex(),f[f'v_{a}'])
    ck('allv',hashlib.sha3_256(al).hexdigest(),f['sha3_256_of_all_v']); Tb=T.to_bytes(32,'big'); ck('T',Tb.hex(),f['T'])
    prk=hmac.new(Tb,Wv,'sha256').digest(); ck('F',hmac.new(prk,b'NiuMeta_PepperT_F_v1'+ctx+b'\1','sha256').digest().hex(),f['F'])
# —— 尺寸：按 §3 的布局实际编码 ——
Zb=lambda k:bytes(k)                       # k 个占位字节
def cpt(k): return bytes([k<<2]) if k<64 else struct.pack('<H',(k<<2)|1) if k<16384 else struct.pack('<I',(k<<2)|2)
u64=lambda x:struct.pack('<Q',x)
PKb=Zb(1184+32); ENVOV=1+2+(1088+32)+16    # X-Wing 公钥；信封 v3 的固定开销（05）
env=lambda pt:Zb(ENVOV)+pt
A1=Ai(1); A12=[a for a in A1 if 2 in SUB[a]]
contrib=u8(1)+sid+u8(1)+u8(2)+b''.join(Zb(32) for _ in A12)
deliver=u8(1)+Zb(32)+u8(1)+u8(2)+u8(1)+u16(1)+b''.join(Zb(32) for _ in A12)
backup=u8(1)+gh+u8(1)+Zb(32)+Zb(32)+u8(1)+u16(1)+sid+b''.join(Zb(32) for _ in A1)
seal=u8(1)+gh+u8(1)+Zb(32)+Zb(12)+(u8(1)+u16(1)+b''.join(Zb(32) for _ in A1))+Zb(16)
purpose={'hcr':u8(0)+Zb(32)+Zb(16)+u8(0),'face':u8(0)+Zb(32)+Zb(32)+Zb(4)}
hdr=lambda k:u8(1)+gh+u16(1)+u8(1)+u8(1)+u8(1)+Zb(32)+u8(1)+purpose[k]+u16(0)+u64(0)+Zb(32)+u8(1)
part=lambda k:u8(1)+sid+u8(1)+u8(1)+u8(0)+cpt(k)+Zb(32*k)
chunkrec=lambda k:u8(1)+u16(1)+u8(0)+cpt(k)+Zb(32*k)
ver=lambda:u8(1)+u16(1)+u8(12)+u8(7)+u8(4)+u8(2)+sid+Zb(32)+u64(0)+u8(1)+u16(0)+u16(0)
opt=lambda b:u8(0) if b is None else u8(1)+b
tagrec=lambda:Zb(32)+u16(1)+u32(0)+u16(0)+Zb(32)+b'UTO'+Zb(32)+u8(1)+u8(1)+Zb(32)
S={'KtGenKeyV1':len(u8(1)+sid+u8(1)+PKb),'KtGenPartV1_full(120 items)':len(part(120)),'KtGenPartV1_last(102 items)':len(part(102)),
 'KtGenSentV1':len(u8(1)+sid+u8(1)+Zb(32*11)),'KtContribV1_plain':len(contrib),'KtContrib_envelope':len(env(contrib)),'contrib_envelopes_total':12*11*len(env(contrib)),
 'KtEvalHeaderV1':{k:len(hdr(k)) for k in purpose},
 'eval_request_envelope(n_elem)':{str(k):len(env(Zb(32)+Zb(32*k))) for k in range(1,5)},
 'eval_response_body(n_elem)':{str(k):len(u8(1)+Zb(32)+u8(1)+Zb(12)+b''.join(Zb(32) for _ in range(k*len(A1)))+Zb(16)) for k in range(1,5)},
 'per_registration_response_bytes_3elem_2layers':sum(len(Zb(32))*3*len(Ai(i)) for i in range(1,13))*2,
 'resp_merkle_siblings_max(n_elem=4)':next(h for h in range(20) if 2**h>=4*len(A1)),
 'KtReplaceVoteV1':len(u8(1)+u8(1)+Zb(32)+Zb(32)),'KtKeyRequestV1':len(u8(1)+u8(1)+Zb(32)+PKb),
 'KtKeyDeliveryV1_plain_1ver':len(deliver),'KtKeyDelivery_envelope_1ver':len(env(deliver)),
 'KtSlotReadyV1':len(u8(1)+u8(1)+Zb(32)+PKb),'KtEvalKeySetV1':len(u8(1)+u8(1)+PKb),
 'KtDaoRosterV1(k=1,k=12)':[len(u8(1)+u8(1)+cpt(k)+b''.join(u8(i)+Zb(32)+Zb(32) for i in range(k))) for k in (1,12)],
 'KtRegMarkV1(class 1,2)':[len(u8(1)+u8(c)+o+u8(1)+u32(0)) for c,o in ((1,b'UTO'),(2,Zb(32)))],
 'KtBackupV1_plain_1ver':len(backup),'KtBackup_envelope_1ver':len(env(backup)),'KtLocalSealV1_1ver':len(seal),
 'KtRosterV1':len(u8(1)+b''.join(Zb(32)+Zb(32)+u64(0)+Zb(32) for _ in range(12))),'KtEvalKeyV1':len(u8(1)+PKb),
 'KtCandV1':[len(u8(1)+Zb(32)+Zb(32)+u64(0)+opt(x)) for x in (None,Zb(64))],'KtVoteV1':len(u8(1)+u16(0)+u32(0)),
 'KtTenureV1':len(u8(1)+u8(1)+u64(0)),'KtVersionV1':len(ver()),
 'KtCommitChunkV1':[len(chunkrec(120)),len(chunkrec(84))],'commit_chunks_total':7*len(chunkrec(120))+len(chunkrec(84)),
 'KtWindowV1':[len(u8(1)+u32(0)+opt(x)) for x in (None,u32(0))],
 'KtRegStopV1(k=1,k=8)':[len(u8(1)+cpt(k)+b''.join(u32(0)+u32(0) for _ in range(k))) for k in (1,8)],
 'KtFlowV1_fixed_and_per_requester':[len(u8(1)+u32(0)+u32(0)),len(Zb(32)+u32(0)+u32(0))],
 'KtStateV1':len(u8(1)+u16(1)+u8(0)+u16(0)+u32(0)+u32(0)+u32(0)+u32(0)),
 'KtGenRoundV1':len(u8(1)+sid+u16(1)+u32(1)+u8(1)+u64(0)+u16(0)*3+Zb(32*12)),'TagRecord':len(tagrec()),'KtAcctRegV1':len(u8(1)+Zb(32)+u16(0)+u8(0)),
 'kind3_result':len(u16(1)+Zb(32)+Zb(32)+Zb(32))}
assert 7*120+84==924 and 120*3+102==len(A1) and len(A12)==210
Zs=V['sizes']
for k in Zs: ck('size '+k,S.get(k,'缺'),Zs[k])
for k in S: ck('size? '+k,k in Zs,True)
# —— 记录示例：逐字节重建 ——
R=V['records']; root=bytes.fromhex(g['commit_root']); root2=fill('kt-commit-root-2')
tg,bk,ac=fill('kt-tag'),fill('kt-bucket'),fill('kt-account')
kv1=H('NiuMeta_Exec_KtVersions_v1',u8(1)+u16(1)+root); kv2=H('NiuMeta_Exec_KtVersions_v1',u8(2)+u16(1)+root+u16(2)+root2)
ck('ktv1',kv1.hex(),R['kt_versions_1ver']); ck('root2',root2.hex(),R['commit_root_2']); ck('ktv2',kv2.hex(),R['kt_versions_2ver'])
ck('kind3',(u16(1)+kv1+tg+bk).hex(),R['kind3_result'])
ck('tag',tg.hex(),R['tag']); ck('bucket',bk.hex(),R['bucket_key']); ck('account',ac.hex(),R['account'])
tr=lambda t,h:(ac+u16(1)+u32(t)+u16(h)+bk+b'UTO'+fill('kt-verifier')+b'\1\1'+bytes(32)).hex()
ck('tagrec',tr(1000,0),R['TagRecord_plain(created_at=1000)']); ck('tagrec w',tr(5100,1),R['TagRecord_waiting(created_at=5100,hold=1)'])
ck('acctreg',(b'\1'+tg+b'\3\0\5').hex(),R['KtAcctRegV1'])
vr=lambda st,ch,w:(b'\1'+u16(1)+bytes([12,7,4,2])+sid+root+u64(100)+u8(st)+u16(ch)+u16(w)).hex()
ck('ver cur',vr(1,0,0),R['KtVersionV1_current']); ck('ver dep',vr(3,0b1000100,1),R['KtVersionV1_deprecated(slots 3,7 exposed; window 1)'])
ck('win open',(b'\1'+u32(5000)+b'\0').hex(),R['KtWindowV1_open(open_at=5000)'])
ck('win set',(b'\1'+u32(5000)+b'\1'+u32(5400+365*24)).hex(),R['KtWindowV1_close_set(new version at 5400)'])
ck('stop open',(b'\1'+cpt(1)+u32(0)+b'\xff'*4).hex(),R['KtRegStopV1_open(from=0)'])
ck('stop re',(b'\1'+cpt(1)+u32(0)+u32(7000)).hex(),R['KtRegStopV1_reopened(until=7000)'])
ros=b'\1'+b''.join(op[i]+nd[i]+u64(1)+fill(f'kt-evalpk-{i+1}') for i in range(11))+bytes(104)
ck('roster',hashlib.sha3_256(ros).hexdigest(),R['KtRosterV1_slot12_vacant_sha3_256']); ck('roster len',len(ros),R['KtRosterV1_len'])
ck('dao',(b'\1\1'+cpt(1)+u8(12)+fill('kt-operator-13')+fill('kt-node-13')).hex(),R['KtDaoRosterV1(deprecate, slot 12)'])
ck('mark1',(b'\1\1UTO\1'+u32(0)).hex(),R['KtRegMarkV1(stop issuer UTO from 0)']); ck('mark2',(b'\1\2'+fill('kt-verifier')+b'\1'+u32(6000)).hex(),R['KtRegMarkV1(stop verifier from 6000)']); ck('verifier',fill('kt-verifier').hex(),R['verifier']); ck('D',365*24,R['D_active_epochs'])
print('核对',n,'项，不符',len(bad)); [print(b) for b in bad]
sys.exit(1 if bad else 0)
