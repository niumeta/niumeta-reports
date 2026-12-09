/* 候选改法的粗估（不是定稿）：抽签 D 的种子取自高度 e。
 *  当块执行 -> 下一次抽签在 e+1，种子含 r_{e+1}（作放行决定时未知，除非 P0(e+1) 是自己人，概率 = 在席占比）
 *  未当块执行（被闸挡住）-> D 可在 (e, e+X] 内任一块执行，到期照换；下一次抽签固定在 e+X+1，种子届时才定
 * 对手（能关闸时）：D 不利 -> 拖到期限；D 不坏但“已知下一次不有利” -> 拖一块（换成未知的下一次）
 * 用法: ratchet3 占池% X 抽签次数 种子 [cap: 1=任何时候都能关闸（上界）] */
#include <stdio.h>
#include <stdlib.h>
#include <stdint.h>
#define N 325
#define SE 129
#define TH 99
static uint64_t S; static uint64_t rnd(void){ S+=0x9E3779B97F4A7C15ULL; uint64_t z=S; z=(z^(z>>30))*0xBF58476D1CE4E5B9ULL; z=(z^(z>>27))*0x94D049BB133111EBULL; return z^(z>>31); }
static double U(void){ return (rnd()>>11)*(1.0/9007199254740992.0); }
int main(int ac,char**av){ int A=atof(av[1])/100*N+.5, X=atoi(av[2]); long T=atol(av[3]); S=atol(av[4]); int cap=ac>5?atoi(av[5]):0;
  int a=(int)(A*(double)SE/N+.5); double up=U(),uq=U(),nup=U(),nuq=U(); double tm=0,sum=0,c31=0,c43=0,c69=0; int mx=0;
  for(long k=0;k<T;k++){ int p=up<(double)a/SE, q=uq<(double)(A-a)/(N-SE), d=q-p; int hon=SE-a-(p?0:1); int can=cap||hon<TH; double dt=1; int a_before=a;
    if(can){ if(d<0){ dt=X+1; /* 压到期限：期限内组成不变 */ sum+=a*(double)X; c31+=(a>=31)*X; c43+=(a>=43)*X; c69+=(a>=69)*X; tm+=X; a+=d; sum+=a; c31+=a>=31; c43+=a>=43; c69+=a>=69; tm+=1; goto next; }
      else { int informed=U()<(double)a/SE; int a2=a+d; int p2=nup<(double)a2/SE, q2=nuq<(double)(A-a2)/(N-SE); if(informed && q2-p2<0){ a+=d; sum+=a*(double)(X+1); c31+=(a>=31)*(X+1.0); c43+=(a>=43)*(X+1.0); c69+=(a>=69)*(X+1.0); tm+=X+1; nup=U(); nuq=U(); goto next; } } }
    a+=d; sum+=a; c31+=a>=31; c43+=a>=43; c69+=a>=69; tm+=1; (void)a_before; (void)dt;
    next: up=nup; uq=nuq; nup=U(); nuq=U(); if(a>mx) mx=a; }
  printf("占池 %s%% X=%d cap=%d 平均 %.1f 席 最多 %d >=31 %.4f >=43 %.4f >=69 %.4f 换届率 %.3f\n",av[1],X,cap,sum/tm,mx,c31/tm,c43/tm,c69/tm,T/tm); }
