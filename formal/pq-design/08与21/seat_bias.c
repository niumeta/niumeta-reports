/* 换届写法与信标偏置的合并仿真。129 席、池 325；席位有身份，禁选跟人走；seed_g = mix(seed_{g-1}, 贡献_{g-3})，seed_g 决定 R_{g+2} 的换入（写法 1 还决定换出）与 P0(g+1)。
 * 用法：seat_bias 占池% 换出 能力 断网比例 w c 高度数 种子 [初始作恶席]
 *   换出 1 = 按种子抽（甲）   2 = 在席最久者（丙，本规格）
 *   能力（按位）1 作恶贡献者可在“揭示 / 缺席”间选，沿连续的自己人完整前瞻（至多 8 层）
 *               2 断网：每高度以“断网比例”的概率能抹掉诚实贡献者而自己看得到
 *               4 旧稿的信标起点漏洞（I-1）：作恶在席 >= 31 时，对任何诚实贡献者都能二选一
 *               8 扣压脉冲：作恶在席 >= 31 时否决一切诚实提案，每块都由自己人出，诚实休息席的脉冲一概不收，40 块后不再是换入候选；
 *                 不足 31 席时诚实提案恢复，脉冲照收
 *               16 迟交（不采用，只供对照）：作恶贡献者可等到其后两个诚实揭示公开后再决定
 * 编译：-DBAN=块数 改禁选期；-DCAP=42 给生效禁选设人数上限（不采用，只供对照）
 * 效用 = 换入作恶 - 换出作恶 + w·(下一贡献者作恶) - c·(自己人缺席)；w、c 由外层网格取最坏。 */
#include <stdio.h>
#include <stdlib.h>
#include <stdint.h>
#include <string.h>
#define N 325
#define SEATS 129
#define SETDELAY 32
#ifndef BAN
#define BAN 1200
#endif
#define DEPTH 8
#define RING 64
typedef uint64_t u64;
static int A, popm, cap; static double w, c, QF; static u64 KEY;
static inline u64 mix(u64 a, u64 b){ u64 x=a*0x9E3779B97F4A7C15ULL ^ (b+0xD1B54A32D192ED03ULL); x^=x>>32; x*=0xD6E8FEB86659FD93ULL; x^=x>>32; x*=0xD6E8FEB86659FD93ULL; x^=x>>32; return x; }
static unsigned char in[N]; static long bf[N], bt[N], pulse[N]; static int fifo[1<<12]; static long qh,qt; static int stale_on; static long curh;
#define Q(i) fifo[(i)&4095]
static int adv(int i){ return i<A; }
static u64 reveal(int i,long h){ return mix(mix(KEY,i),(u64)h)|1; }
static int pick0(u64 s,long h){
#ifdef CAP
  { static int bl[N]; int nb=0; for(int i=0;i<N;i++) if(in[i]&&bf[i]<=h&&h<bt[i]) bl[nb++]=i;
    if(nb>CAP){ for(int x=0;x<CAP;x++) for(int y=x+1;y<nb;y++) if(bf[bl[y]]<bf[bl[x]]){ int t=bl[x]; bl[x]=bl[y]; bl[y]=t; }
      u64 b=~0ULL,k=mix(s,3); int p=-1; for(int i=0;i<N;i++) if(in[i]){ int z=0; for(int x=0;x<CAP;x++) z|=bl[x]==i; u64 v=mix(k,i); if(!z&&v<b){b=v;p=i;} } return p; } }
#endif
   u64 b1=~0ULL,b2=~0ULL,k=mix(s,3); int p1=-1,p2=-1; for(int i=0;i<N;i++) if(in[i]){ u64 x=mix(k,i); if(bf[i]<=h&&h<bt[i]){ if(x<b2){b2=x;p2=i;} } else if(x<b1){b1=x;p1=i;} } return p1>=0?p1:p2; }
static int pickpop(u64 s){ if(popm==2) return Q(qh); u64 b=~0ULL,k=mix(s,1); int p=-1; for(int i=0;i<N;i++) if(in[i]){ u64 x=mix(k,i); if(x<b){b=x;p=i;} } return p; }
static int pickpush(u64 s){ u64 b=~0ULL,k=mix(s,2); int p=-1; for(int i=0;i<N;i++) if(!in[i]&&(adv(i)||!stale_on||curh-pulse[i]<=40)){ u64 x=mix(k,i); if(x<b){b=x;p=i;} } return p; }
typedef struct { int pop,push; } sw;
static int step(u64 s,long g,sw*z){ int p=pick0(s,g+1); z->push=pickpush(s); if(z->push<0){ z->pop=-1; return p; } z->pop=pickpop(s); in[z->pop]=0; in[z->push]=1; if(popm==2){ qh++; Q(qt)=z->push; qt++; } return p; }
static void undo(sw*z){ if(z->push<0) return; in[z->push]=0; in[z->pop]=1; if(popm==2){ qh--; qt--; } }
static int cutnow;
static double V(long h,u64 sp,const int*q,int d,int*best){ if(best)*best=1; if(d==0||!(((cap&1)&&adv(q[0]))||(best&&cutnow&&!adv(q[0])))) return 0; double bv=-1e9;
  for(int o=1;o>=0;o--){ u64 s=mix(sp,o?reveal(q[0],h):2); sw z; int p=step(s,h+3,&z); double del=z.push<0?0:adv(z.push)-adv(z.pop); int nq[4]={q[1],q[2],q[3],p};
    double v=del+w*adv(p)-(o?0:(adv(q[0])?c:-c))+V(h+1,s,nq,d-1,NULL); undo(&z); if(v>bv+1e-12){bv=v; if(best)*best=o;} } return bv; }
int main(int ac,char**av){ double al=atof(av[1])/100; popm=atoi(av[2]); cap=atoi(av[3]); QF=atof(av[4]); w=atof(av[5]); c=atof(av[6]); long T=atol(av[7]); KEY=mix(atol(av[8]),77);
  A=(int)(al*N+0.5); for(int i=0;i<N;i++){bf[i]=bt[i]=-1;pulse[i]=0;}
  for(int k=0,x=0;k<SEATS;x++){ int i=mix(KEY,1000+x)%N; if(!in[i]){in[i]=1;Q(qt)=i;qt++;k++;} }
  static int p0[RING]; static u64 sd[RING]; u64 s=mix(KEY,5); for(int g=0;g<=3;g++){ sw z; s=mix(s,g); p0[(g+1)%RING]=step(s,g,&z); sd[g]=s; }
  double sum=0; long c31=0,c43=0,c69=0,m=0,f43=-1,f69=-1,ab=0; int mx=0,a=0; for(int i=0;i<A;i++) a+=in[i];
  for(long h=1;h<T;h++){ curh=h; int q[4]; for(int i=0;i<4;i++) q[i]=p0[(h+i)%RING]; int o=1;
    cutnow=((cap&2)&&(mix(KEY^99,h)>>11)*(1.0/9007199254740992.0)<QF)||((cap&4)&&a>=31);
    if(cap&8){ stale_on=1; if(a<31) for(int i=0;i<N;i++) pulse[i]=h; else for(int i=0;i<N;i++) if(in[i]) pulse[i]=h; }
    if(cap&7) V(h,sd[(h+2)%RING],q,DEPTH,&o);
    if((cap&16)&&adv(q[0])){ double bv=-1e9; for(int mk=0;mk<8;mk++){ int ok=1; for(int i=0;i<3;i++) if(!adv(q[i])&&(mk>>i&1)) ok=0; if(!ok) continue;
        u64 sp=sd[(h+2)%RING]; sw z[3]; double v=0; for(int i=0;i<3;i++){ int x=mk>>i&1; sp=mix(sp,x?2:reveal(q[i],h+i)); int p=step(sp,h+3+i,&z[i]); v+=adv(z[i].push)-adv(z[i].pop)+w*adv(p)-(x?c:0); }
        for(int i=2;i>=0;i--) undo(&z[i]); if(v>bv+1e-12){ bv=v; o=!(mk&1); } } }
    if(!o){ ab++; bf[q[0]]=h+SETDELAY; bt[q[0]]=h+SETDELAY+BAN; }
    u64 ns=mix(sd[(h+2)%RING],o?reveal(q[0],h):2); sw z; p0[(h+4)%RING]=step(ns,h+3,&z); sd[(h+3)%RING]=ns;
    if(z.push>=0) a+=adv(z.push)-adv(z.pop);
    sum+=a; c31+=a>=31; c43+=a>=43; c69+=a>=69; if(a>=43&&f43<0) f43=h; if(a>=69&&f69<0) f69=h; if(a>mx) mx=a; m++; }
  printf("%g pop%d cap%d cut%g w%g c%g mean %.2f max %d p31 %.5f p43 %.5f p69 %.5f first43 %ld first69 %ld absent %.4f\n",al*100,popm,cap,QF,w,c,sum/m,mx,(double)c31/m,(double)c43/m,(double)c69/m,f43,f69,(double)ab/T); }
