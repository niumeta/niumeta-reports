/* 独立复核：08a.2.22 ①⑤ 下，能关闸者借“何时放行”挑选下一次抽签的种子。
 * 129 席、门限 99、池 325。每高度一个独立种子 s_h（提前 LOOK 块可知）。
 * 待执行抽签 D 固定（种子 u 不变）；D 在高度 g' 执行后，下一次抽签用 seed_{g'+1}。
 * 对手策略 strat:
 *   0 诚实（从不关闸）
 *   1 起草者口径：只拖延对己不利的当前抽签（d<0），至多 X 块
 *   2 本复核：当前抽签不利则拖到期限；否则若“现在放行后下一次抽签”(用 seed_{h+1}) 不是有利的，就继续关闸，至多 X 块
 * 关闸能力 cap:
 *   0 只有作恶席 >= 30/31 时（少签）    1 另加：本块提议者是作恶席时也可（少收签名）
 * 用法: ratchet2 占池% strat cap X 块数 种子 */
#include <stdio.h>
#include <stdlib.h>
#include <stdint.h>
#define N 325
#define SE 129
#define TH 99
static uint64_t S; static uint64_t rnd(void){ S+=0x9E3779B97F4A7C15ULL; uint64_t z=S; z=(z^(z>>30))*0xBF58476D1CE4E5B9ULL; z=(z^(z>>27))*0x94D049BB133111EBULL; return z^(z>>31); }
static double U(void){ return (rnd()>>11)*(1.0/9007199254740992.0); }
int main(int ac,char**av){ int A=atof(av[1])/100*N+.5, strat=atoi(av[2]), cap=atoi(av[3]), X=atoi(av[4]); long T=atol(av[5]); S=atol(av[6]);
  int a=(int)(A*(double)SE/N+.5);
  /* 每高度的种子用两个均匀数表示：up 决定换出者是否作恶，uq 决定换入者是否作恶（按执行时的组成判定） */
  double up=U(), uq=U();           /* 待执行抽签的种子 */
  double nup=U(), nuq=U();         /* seed_{h+1}：若本高度放行，下一次抽签用它 */
  int age=0; long c31=0,c43=0,c69=0,first69=-1,ex=0; double sum=0; int mx=0;
  for(long h=0;h<T;h++){
    int p = up < (double)a/SE;                 /* 1 = 换出作恶席 */
    int q = uq < (double)(A-a)/(N-SE);         /* 1 = 换入作恶席 */
    int d=q-p;
    int hon=SE-a-(p?0:1);
    int can = (hon<TH) || (cap && U() < (double)a/SE);
    int hold=0;
    if(strat>=1 && can && age<X-1+ (strat==1)){   /* 期限：同一种子至多压 X 块 */
      if(d<0) hold=1;
      else if(strat==2){ int a2=a+d; int p2 = nup < (double)a2/SE, q2 = nuq < (double)(A-a2)/(N-SE); if(q2-p2<=0 && !(d>0 && 0)) hold=1; }
    }
    if(strat>=1 && age>=X) hold=0;
    if(hold){ age++; }
    else { a+=d; ex++; age=0; up=nup; uq=nuq; }
    nup=U(); nuq=U();              /* 时间前进一块，新的 seed_{h+2} 变为“下一高度的种子” */
    sum+=a; c31+=a>=31; c43+=a>=43; c69+=a>=69; if(a>=69&&first69<0) first69=h; if(a>mx) mx=a; }
  printf("占池 %s%% 策略%d 关闸能力%d X=%d  平均 %.1f 席 最多 %d  >=31 %.4f  >=43 %.4f  >=69 %.4f  首次>=69 于第 %ld 块  换届率 %.3f\n",av[1],strat,cap,X,sum/T,mx,(double)c31/T,(double)c43/T,(double)c69/T,first69,(double)ex/T); }
