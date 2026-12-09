#!/usr/bin/env python3
"""规格 10 / 11 示例值。用法：gen.py <rfc9380.txt> <向量与模型_01至04 目录>"""
import sys, struct, hashlib; sys.path.append(sys.argv[2])
from blake3 import blake3
import nums_h2c as nums, pq
u8=lambda x:bytes([x]);u16=lambda x:struct.pack('<H',x);u32=lambda x:struct.pack('<I',x);u64=lambda x:struct.pack('<Q',x)
compact=lambda n:u8(n<<2) if n<64 else u16(n<<2|1) if n<1<<14 else u32(n<<2|2)
vec=lambda b:compact(len(b))+b; lst=lambda l:compact(len(l))+b''.join(map(u16,l))
H=lambda c,m,n=32:blake3(m,derive_key_context=c).digest(length=n); fill=lambda l,n=32:H('NiuMeta_SpecFiller_v1',l.encode(),n)
s3=lambda b:hashlib.sha3_256(b).hexdigest()
P=nums.points()
F=[('version',u8(1)),('pq_epoch_ms',u32(3600000)),('sunset_epoch',u32(534696)),('t_self',b''.join(map(u32,(24,72,168)))),('t_rec',b''.join(map(u32,(168,336,720)))),
('cooldown_margin',u16(72)),('sig_horizon',u16(168)),('pin_maturity',u32(4320)),('retire_lead',u16(168)),('roster_notice',u16(24)),('alarm_window',u16(720)),('dormant_after',u32(17520)),('hash_every',u32(14400)),
('stale_xshard',u32(128)),('stale_ticket',u32(10)),('stale_link',u32(300)),('stale_spv',u32(128)),('gated_caps',u32(0x0f)),
('constitution_root',fill('constitution-root-1')),('constitution_root_sha3',fill('constitution-root-2')),
('canary_ed25519',P[1]),('canary_p256',P[2]),('canary_secp256k1',P[3]),('canary_bls_g1',P[4]),('canary_msg',vec(b'NiuMeta_Canary_Message_v1')),
('sig_algs',lst([1,0x101,0x102,0x201])),('schemes',lst([0x101,0x102,0x201,0x281,0x282,0x283,0x401])),('kems',lst([1])),('certs',lst([0x101,0x201,0x1101,0x1201]))]
o=0
for n,b in F: print(f'{o:4d} {len(b):3d} {n:24s} {b.hex() if len(b)<40 else b.hex()[:40]+"…"}'); o+=len(b)
R=b''.join(b for _,b in F); print('总长',len(R)); print('记录全文',R.hex()); root=H('NiuMeta_PqGenesis_v1',R); print('pq_genesis 根',root.hex())
need=lambda N:N//2+1
print('告警门限',{N:need(N) for N in (3,10,1000,14000)})
ap={0x101:2492,0x102:3381,0x201:7928,0x283:29866}; slot=lambda *q:2+sum(2+ap[x] for x in q)
print('告警票见证',slot(0x201),'1,000 人过半 MB',need(1000)*(slot(0x201)+218)/1e6)
print('一笔可容 0x0201 槽数',(65536-2)//(2+ap[0x201]),'8 槽',slot(*[0x201]*8),'5 人取 4 混合 / 哈希',slot(*[0x102]*4),slot(*[0x201]*4),'守护人 m=3 / 4 / 5 + 发起人 + 两份持钥证明',[slot(*[0x201]*(m+2),0x101) for m in (3,4,5)])
# 哈希腿证书（08 布局，元素换长）
S=7856; V=148+S; print('票',V,'列表叶',37+S,'盖章叶',1+64+S,'盖章单签',81+32+4+64+S)
for n,t in ((10,7),(129,99)):
    L=lambda k:62+S*k
    print(n,'席 侧车 门限/全员',L(t),L(n),'两轮票每席每拍',2*(n-1)*V,'Mbps %.2f'%(2*(n-1)*V*8/6e6),'日存 GB %.2f–%.2f'%(L(t)*14400/1e9,L(n)*14400/1e9),'送 21 守卫者 Mbps %.1f–%.1f'%(21*L(t)*8/6e6,21*L(n)*8/6e6))
print('盖章侧车 15/21',49+7920*15,49+7920*21,'日 GB %.2f–%.2f'%((49+7920*15)*14400/1e9,(49+7920*21)*14400/1e9))
print('交易扩散 B 混合/哈希',178+2496+40,178+7932+40,'比',round((178+7932+40)/(178+2496+40),2))
z=bytes(44); seg=lambda f,h,at,tx:u8(f)+u64(h)+u32(at)+tx
L=u8(1)+seg(1,5000,1235,fill('canary-tx'))+seg(2,5000,1235,fill('canary-tx'))+bytes(45)+bytes(45); print('LatchV1',len(L),L.hex())
th=lambda n:max(-(-2*n//3),2); print('t(N)',{n:th(n) for n in (3,5,7,9,12,13)})
mem=sorted(fill(f'senator-{i}') for i in range(5)); ros=u8(1)+u8(1)+u32(0)+u32(0)+u8(4)+u8(2)+compact(5)+b''.join(mem); print('GovRosterV1',len(ros),ros.hex())
