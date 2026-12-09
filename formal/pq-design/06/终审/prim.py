# 独立实现：BLAKE3（哈希 / derive_key / XOF）与 ristretto255（RFC 9496），只按标准写
import struct, hashlib, hmac
IV=[0x6A09E667,0xBB67AE85,0x3C6EF372,0xA54FF53A,0x510E527F,0x9B05688C,0x1F83D9AB,0x5BE0CD19]
PERM=[2,6,3,10,7,0,4,13,1,11,12,5,9,14,15,8]
M32=0xffffffff
def comp(cv,words,ctr,blen,flags):
    v=list(cv)+IV[:4]+[ctr&M32,(ctr>>32)&M32,blen,flags]; m=list(words)
    def g(a,b,c,d,x,y):
        v[a]=(v[a]+v[b]+x)&M32; t=v[d]^v[a]; v[d]=((t>>16)|(t<<16))&M32
        v[c]=(v[c]+v[d])&M32; t=v[b]^v[c]; v[b]=((t>>12)|(t<<20))&M32
        v[a]=(v[a]+v[b]+y)&M32; t=v[d]^v[a]; v[d]=((t>>8)|(t<<24))&M32
        v[c]=(v[c]+v[d])&M32; t=v[b]^v[c]; v[b]=((t>>7)|(t<<25))&M32
    for r in range(7):
        g(0,4,8,12,m[0],m[1]);g(1,5,9,13,m[2],m[3]);g(2,6,10,14,m[4],m[5]);g(3,7,11,15,m[6],m[7])
        g(0,5,10,15,m[8],m[9]);g(1,6,11,12,m[10],m[11]);g(2,7,8,13,m[12],m[13]);g(3,4,9,14,m[14],m[15])
        m=[m[i] for i in PERM]
    return [v[i]^v[i+8] for i in range(8)]+[v[i+8]^cv[i] for i in range(8)]
def wd(b): return struct.unpack('<16I',b.ljust(64,b'\0'))
def _chunk(key,c,ctr,fl):
    cv=key; bl=[c[i:i+64] for i in range(0,len(c),64)] or [b'']
    for i,b in enumerate(bl[:-1]): cv=comp(cv,wd(b),ctr,64,fl|(1 if i==0 else 0))[:8]
    return (cv,wd(bl[-1]),ctr,len(bl[-1]),fl|(1 if len(bl)==1 else 0)|2)
def _node(key,data,ctr,fl):
    if len(data)<=1024: return _chunk(key,data,ctr,fl)
    n=1024
    while n*2<len(data): n*=2
    l=comp(*_node(key,data[:n],ctr,fl))[:8]; r=comp(*_node(key,data[n:],ctr+n//1024,fl))[:8]
    return (key,l+r,0,64,fl|4)
def _b3(key,data,fl,n):
    cv,w,ctr,bl,f=_node(key,data,0,fl); out=b''; i=0
    while len(out)<n: out+=struct.pack('<16I',*comp(cv,w,i,bl,f|8)); i+=1
    return out[:n]
def b3(d,n=32): return _b3(IV,d,0,n)
_c={}
def H(ctx,m,n=32):
    if ctx not in _c: _c[ctx]=list(struct.unpack('<8I',_b3(IV,ctx.encode(),32,32)))
    return _b3(_c[ctx],m,64,n)
assert b3(b'').hex()=='af1349b9f5f9a1a6a0404dea36dcc9499bcb25c9adc112b7cc9a93cae41f3262'
def mth(d):
    if not d: return bytes(32)
    if len(d)==1: return b3(b'\0'+d[0])
    n=1
    while n*2<len(d): n*=2
    return b3(b'\1'+mth(d[:n])+mth(d[n:]))
def TREE(ctx,d): return H(ctx,struct.pack('<I',len(d))+mth(d))
# ---- ristretto255
p=2**255-19; L=2**252+27742317777372353535851937790883648493
inv=lambda x:pow(x,p-2,p)
D=-121665*inv(121666)%p; I=pow(2,(p-1)//4,p)
ab=lambda x:(p-x%p)%p if (x%p)&1 else x%p
def sri(u,v):  # SQRT_RATIO_M1
    r=u*pow(v,3,p)*pow(u*pow(v,7,p),(p-5)//8,p)%p; c=v*r*r%p; u%=p
    ok=c==u; fl=c==(-u)%p; fi=c==(-u*I)%p
    if fl or fi: r=r*I%p
    return (ok or fl),ab(r)
INVSQ=sri(1,(-1-D)%p)[1]           # 1/sqrt(a-d)
# RFC 9496 固定值 SQRT_AD_MINUS_ONE（符号按标准）
SADM1=25063068953384623474111414158702152701244531502492656460079210482610430750235
assert SADM1*SADM1%p==(-D-1)%p
ID=(0,1,1,0)
def add(P,Q):
    X1,Y1,Z1,T1=P;X2,Y2,Z2,T2=Q
    A=(Y1-X1)*(Y2-X2)%p;B=(Y1+X1)*(Y2+X2)%p;C=2*D*T1*T2%p;E=2*Z1*Z2%p
    e,f,g,h=B-A,E-C,E+C,B+A
    return (e*f%p,g*h%p,f*g%p,e*h%p)
def dbl(P):
    X,Y,Z,_=P;A=X*X%p;B=Y*Y%p;C=2*Z*Z%p;h=A+B;e=h-(X+Y)*(X+Y);g=A-B;f=C+g
    return (e*f%p,g*h%p,f*g%p,e*h%p)
def mul(k,P):
    k%=L; t=[ID,P]
    for i in range(14): t.append(add(t[-1],P))
    R=ID
    for i in range(63,-1,-1):
        for _ in range(4): R=dbl(R)
        n=(k>>(4*i))&15
        if n: R=add(R,t[n])
    return R
neg=lambda P:((-P[0])%p,P[1],P[2],(-P[3])%p)
def enc(P):
    x0,y0,z0,t0=P;u1=(z0+y0)*(z0-y0)%p;u2=x0*y0%p
    _,iv=sri(1,u1*u2*u2%p);d1=iv*u1%p;d2=iv*u2%p;zi=d1*d2*t0%p
    if (t0*zi%p)&1: x,y,di=y0*I%p,x0*I%p,d1*INVSQ%p
    else: x,y,di=x0,y0,d2
    if (x*zi%p)&1: y=-y%p
    return ab(di*(z0-y)).to_bytes(32,'little')
def dec(b):
    s=int.from_bytes(b,'little')
    if s>=p or s&1: return None
    ss=s*s%p;u1=(1-ss)%p;u2=(1+ss)%p;u22=u2*u2%p;v=(-(D*u1*u1)-u22)%p
    ok,iv=sri(1,v*u22%p);dx=iv*u2%p;dy=iv*dx*v%p;x=ab(2*s*dx);y=u1*dy%p;t=x*y%p
    if not ok or t&1 or y==0: return None
    return (x,y,1,t)
def MAP(t):
    r=I*t*t%p;u=(r+1)*(1-D*D)%p;v=(-1-r*D)*(r+D)%p
    ok,s=sri(u,v); sp=-ab(s*t)%p
    if ok: c=p-1
    else: s=sp;c=r
    N=(c*(r-1)*pow(D-1,2,p)-v)%p
    w0=2*s*v%p;w1=N*SADM1%p;w2=(1-s*s)%p;w3=(1+s*s)%p
    return (w0*w3%p,w2*w1%p,w1*w3%p,w0*w2%p)
def xmd(msg,dst,n):
    dp=dst+bytes([len(dst)]);b0=hashlib.sha512(bytes(128)+msg+n.to_bytes(2,'big')+b'\0'+dp).digest()
    b=hashlib.sha512(b0+b'\1'+dp).digest();o=b;i=2
    while len(o)<n:
        b=hashlib.sha512(bytes(x^y for x,y in zip(b0,b))+bytes([i])+dp).digest();o+=b;i+=1
    return o[:n]
DST=b"HashToGroup-OPRFV1-\x00-ristretto255-SHA512"
def H2G(m):
    u=xmd(m,DST,64);f=lambda b:(int.from_bytes(b,'little')&(2**255-1))%p
    return add(MAP(f(u[:32])),MAP(f(u[32:])))
def Out(i,u): return hashlib.sha512(len(i).to_bytes(2,'big')+i+b'\0\x20'+u+b'Finalize').digest()
def hk(salt,ikm,info): return hmac.new(hmac.new(salt,ikm,hashlib.sha256).digest(),info+b'\1',hashlib.sha256).digest()
_by=4*inv(5)%p; _bx=sri((_by*_by-1)%p,(D*_by*_by+1)%p)[1]
G=(_bx,_by,1,_bx*_by%p)
assert enc(G).hex()=='e2f2ae0a6abc4e71a884a961c500515f58e30b6aa582dd8db6a65945e08d2d76'
assert enc(add(G,G)).hex()=='6a493210f7499cd17fecb510ae0cea23a110e8d5b901f8acadd3095c73a3b919'
# RFC 9497 A.1.1：按公开向量核 HashToGroup / 盲化 / 求值 / 输出
sk=int.from_bytes(bytes.fromhex('5ebcea5ee37023ccb9fc2d2019f9d7737be85591ae8652ffa9ef0f4d37063b0e'),'little')
r=int.from_bytes(bytes.fromhex('64d37aed22a27f5191de1c1d69fadb899d8862b58eb4220029e036ec4c1f6706'),'little')
B=mul(r,H2G(b'\0')); Z=mul(sk,B); U=mul(pow(r,-1,L),Z)
assert enc(B).hex()=='609a0ae68c15a3cf6903766461307e5c8bb2f95e7e6550e1ffa2dc99e412803c'
assert enc(Z).hex()=='7ec6578ae5120958eb2db1745758ff379e77cb64fe77b0b2d8cc917ea0869c7e'
assert Out(b'\0',enc(U)).hex().startswith('527759c3d9366f277d8c6020418d96bb')
