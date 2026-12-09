/* 换届写法的故障对比。用法：fault_sim 写法 n 池 k 样本 种子 [every] [脉冲周期] [就绪窗]
 * 全员在线跑 2n+48 块后，池中随机 k 台同一刻永久掉线（休息席的脉冲此刻仍新鲜），再跑 1500 块。
 * 只计掉线当刻在席者坏的不超过 n-t 台的样本（否则当场就停，与换届写法无关）。名册提前两块承诺。脉冲缺省每 16 块一次，40 块内算就绪。
 * 写法 1 甲：换出、换入都按当块种子抽，没有闸
 *      2 甲加缺席优先换出与冷却（现行缺席判据：连续 8 块未签且经 f+1 名不同提议者）
 *      3 旧稿：裕度闸 + 沿用种子，至多压 16 块
 *      4 乙：抽签定在固定时刻；被闸挡住的在 X = 64 块内放行或到期照换，下一次抽签在 e+X+1
 *      5 丙：换出在席最久者，换入按当块种子抽，没有闸，没有缺席记录（本规格）
 * every：每几块换一次（缺省 1）。 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdint.h>
#define MP 400
static uint64_t S; static inline uint64_t rnd(void){ S+=0x9E3779B97F4A7C15ULL; uint64_t z=S; z=(z^(z>>30))*0xBF58476D1CE4E5B9ULL; z=(z^(z>>27))*0x94D049BB133111EBULL; return z^(z>>31); }
static int thr(int n){ int f=(n-1)/3,a=(99*n+128)/129; if(n>=129) return 99; return a<n-f?a:n-f; }
static inline uint64_t sc(uint64_t seed,int d,int i){ uint64_t z=seed^((uint64_t)d<<60)^((uint64_t)(i+1)*0x9E3779B97F4A7C15ULL); z=(z^(z>>30))*0xBF58476D1CE4E5B9ULL; z=(z^(z>>27))*0x94D049BB133111EBULL; return z^(z>>31); }
int main(int ac,char**av){ int pol=atoi(av[1]),n=atoi(av[2]),P=atoi(av[3]),k=atoi(av[4]); long T=atol(av[5]); S=atol(av[6]); int every=ac>7?atoi(av[7]):1,PE=ac>8?atoi(av[8]):16,PF=ac>9?atoi(av[9]):40; int t=thr(n),f=(n-1)/3;
  long valid=0,halt=0,maxlag=0,need1=0,early=0; double clr=0; long clrn=0; int X=pol==3?16:64;
  for(long s=0;s<T;s++){ static int in[4][MP],on[MP],run[MP],cool[MP],sig[2][MP]; static long pulse[MP],ent[MP]; static unsigned char seen[MP][MP]; static int ns[MP];
    memset(in,0,sizeof in); memset(run,0,sizeof run); memset(cool,0,sizeof cool); memset(seen,0,sizeof seen); memset(ns,0,sizeof ns); memset(sig,0,sizeof sig);
    for(int i=0;i<P;i++){ on[i]=1; pulse[i]=-(long)(rnd()%PE); ent[i]=0; }
    for(int c=0;c<n;){ int i=rnd()%P; if(!in[0][i]){ for(int q=0;q<4;q++) in[q][i]=1; ent[i]=-c; c++; } }
    int ok=1,counted=0,held=0,D=2*n+48+rnd()%16; uint64_t seed=0; long sh=0,next=0,cleared=-1,h,H=D+1500; int up=0;
    for(h=1;h<H;h++){ int*R=in[h&3];
      if(h==D){ for(int c=0;c<k;){ int i=rnd()%P; if(on[i]){ on[i]=0; c++; } } int d=0; for(int i=0;i<P;i++) d+=R[i]&&!on[i]; if(d>n-t){ ok=0; break; } counted=1; }
      up=0; for(int i=0;i<P;i++) up+=R[i]&&on[i]; if(up<t) break;
      int pr; do{ int x=rnd()%n; pr=-1; for(int i=0;i<P;i++) if(R[i]&&x--==0){ pr=i; break; } }while(pr<0||!on[pr]);
      for(int i=0;i<P;i++){ sig[h&1][i]=R[i]&&on[i]; if(on[i]&&(h+i)%PE==0) pulse[i]=h; }
      int*Q=in[(h-1)&3],*L=sig[(h-1)&1];
      if(pol==2||pol==3||pol==4) if(h>1) for(int i=0;i<P;i++) if(Q[i]){ if(L[i]){ run[i]=0; if(ns[i]){ memset(seen[i],0,P); ns[i]=0; } } else { run[i]++; if(!seen[i][pr]){ seen[i][pr]=1; ns[i]++; } } }
      int*A=in[(h+1)&3],*B=in[(h+2)&3]; memcpy(B,A,sizeof in[0]); if(h<3||h%every) continue;
      if(pol==4){ if(!held&&h<next) goto stat; if(!held){ seed=rnd(); sh=h; } } else if(!held){ seed=rnd(); sh=h; }
      int p=-1,q=-1,isabs=0; uint64_t bp=~0ULL,bq=~0ULL;
      if(pol>=2&&pol<=4) for(int i=0;i<P;i++) if(A[i]&&run[i]>=8&&ns[i]>=f+1){ uint64_t x=sc(seed,1,i); if(x<bp){bp=x;p=i;isabs=1;} }
      if(p<0){ if(pol==5){ long b=1L<<60; for(int i=0;i<P;i++) if(A[i]&&ent[i]<b){ b=ent[i]; p=i; } } else for(int i=0;i<P;i++) if(A[i]){ uint64_t x=sc(seed,1,i); if(x<bp){bp=x;p=i;} } }
      for(int i=0;i<P;i++) if(!A[i]&&h-pulse[i]<=PF&&cool[i]<=h){ uint64_t x=sc(seed,2,i); if(x<bq){bq=x;q=i;} }
      int go=q>=0; if(go&&(pol==3||pol==4)){ int c=0; for(int i=0;i<P;i++) c+=A[i]&&i!=p&&L[i]&&Q[i]; go=c>=t||h-sh>=X; }
      if(go){ B[p]=0; B[q]=1; ent[q]=h; if(isabs) cool[p]=h+16; run[q]=run[p]=0; ns[q]=ns[p]=0; memset(seen[q],0,P); memset(seen[p],0,P);
        if(pol==4){ if(isabs){ if(!held){ /* 当块的抽签改日再做 */ next=h+1; } } else { next = h==sh? h+1 : sh+X+1; held=0; } }
        else held = isabs&&pol==3; } else if(pol==3||pol==4) held=1;
      stat: if(h>=D&&cleared<0){ int d=0; for(int i=0;i<P;i++) d+=B[i]&&!on[i]; if(!d) cleared=h-D; } }
    if(!ok) continue; valid++; if(counted&&h<H){ halt++; if(h-D>maxlag) maxlag=h-D; early+=h-D<=2; need1+=t-up==1; } else if(cleared>=0){ clr+=cleared; clrn++; } }
  printf("写法%d n=%d t=%d 池=%d 掉线%d 每%d块换 脉冲%d/%d 有效%ld 停链%.2f%% 其中2块内%.0f%% 最晚第%ld块 只差1席%.0f%% 换净%.0f块\n",pol,n,t,P,k,every,PE,PF,valid,100.0*halt/valid,halt?100.0*early/halt:0,maxlag,halt?100.0*need1/halt:0,clrn?clr/clrn:-1); }
