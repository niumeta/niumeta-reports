------------------------------- MODULE Joint --------------------------------
(* 08a 与 08 / 21 的联合模型：两阶段投票与高度锁、父块承诺的逐块换届、滞后一块的签名列表、
   出块次序与禁选、信标的在场 / 缺席、全体断电、哈希腿按被签高度切换。
   席 1-4 诚实、5 作恶；每届 4 席、门限 3；席 4 起初在休息区。时间按 view 分轮：一轮之内提案、预投、成证、
   提交、终局一次走完，哪些席收到哪一步由对手任选。滞后量按比例缩小（32 块与 3 块都取最近一块）。
   换届：每块换出在席最久者、换入按种子取的休息席（池 5 席，席外恰一人）；提交证可只落在任意几席手里，也可谁都没有（D 任取）。
   s0 = [s 初始种子, o 创世名册的先后]。开关全 TRUE、Roster = "commit" 即规格；每个负控只改一处。 *)
EXTENDS Naturals, FiniteSets, Sequences, TLC
CONSTANTS MaxH, MaxV, MaxCrash, S0set, O0set,
  LockDur,      (* 锁先落盘 *)
  CertDur,      (* 成锁的预投证随锁落盘 *)
  PinDur,       (* 块体与所带列表在预投之前落盘 *)
  TipDur,       (* 链尖证书先落盘 *)
  LowBound,     (* 解锁证的 view 不低于锁 *)
  Exempt,       (* 附预投证的重提不受"持有揭示即不投缺席块"约束 *)
  BySigned,     (* 重签按被签高度取方案；FALSE = 按本席最新状态 *)
  Roster        (* "commit" 父块承诺、全体计票；"t4" 门限须由留任席凑足；"fallback" view 1 起退回上一届 *)
VARIABLES tip, lk, vc, gone, pc, cc, vw, rel, cr, lost, s0
vars == <<tip, lk, vc, gone, pc, cc, vw, rel, cr, lost, s0>>
Hon == 1..4  Byz == {5}  T == 3  N == 4  R1 == {1,2,3,5}
G == [h |-> 0]
Heights == 1..MaxH
Orders == << <<1,2,3,5>>, <<5,1,2,3>>, <<2,5,3,1>> >>
None == <<>>
Rank(i, s, d) == (i * (((s + d) % 6) + 1)) % 7
Least(S, s, d) == CHOOSE i \in S : \A j \in S : Rank(i, s, d) <= Rank(j, s, d)
RECURSIVE Sd(_), Ord(_), Ban(_), Ev(_)
(* 种子：只由历次"在场 / 缺席"决定 *)
Sd(b) == IF b.h = 0 THEN s0.s ELSE (Sd(b.par) * 2 + b.tag + 1) % 6
(* Ord(b) = 以 b 为父的高度的名册，按在席先后；由 b 的父块末状态派生，由块头 b 承诺。
   换出在席最久者，换入按种子取；不看谁签过名、不看时钟 *)
Ran(q) == {q[i] : i \in DOMAIN q}
Ord(b) == IF b.h <= 1 THEN s0.o ELSE
  LET g == b.par  Q == Ord(g) IN Append(Tail(Q), Least((1..5) \ Ran(Q), Sd(g), 2))
Ros(b) == Ran(Ord(b))
Prev(b) == IF b.h = 0 THEN R1 ELSE Ros(b.par)
Key(i, b, B) == Rank(i, Sd(b), 0) + (IF i \in B THEN 10 ELSE 0)
Nth(b, k) == LET R == Ros(b)  B == Ban(b) IN
  CHOOSE i \in R : Cardinality({j \in R : Key(j, b, B) < Key(i, b, B)}) = k
(* 失约：以 tag = 0 终局的高度，其首位席记禁选，排到次序末尾 *)
Ban(b) == IF b.h = 0 THEN {} ELSE Ban(b.par) \cup (IF b.tag = 0 THEN {Nth(b.par, 0)} ELSE {})
Prop(b, v) == Nth(b, v % N)
Ev(b) == IF b.h = 0 THEN FALSE ELSE b.ev \/ Ev(b.par)
(* 高度 b.h + 1 的方案取其前两块的状态 *)
Hash(b) == IF b.h = 0 THEN FALSE ELSE Ev(b.par)
Legal(b, v) == IF Roster = "fallback" /\ v >= 1 THEN Prev(b) ELSE Ros(b)
Count(S, b, v) == IF Roster = "t4" THEN Cardinality(S \cap Legal(b, v) \cap Prev(b)) ELSE Cardinality(S \cap Legal(b, v))
Init == /\ s0 \in [s : S0set, o : {Orders[i] : i \in O0set}] /\ tip = [s \in Hon |-> G] /\ lk = [s \in Hon |-> None] /\ vc = [s \in Hon |-> None]
        /\ gone = {} /\ pc = {} /\ cc = {} /\ vw = [h \in Heights |-> 0] /\ rel = [h \in Heights |-> FALSE]
        /\ cr = 0 /\ lost = FALSE
(* 一份提案 x = [b, j]：j = 0 无随附证，否则随附 view j-1 的预投证。锁 = <<块, view, 证在手>> *)
MayPre(s, x, h, v) ==
  /\ IF lk[s] = None THEN TRUE ELSE \/ lk[s][1] = x.b
                                    \/ x.j > 0 /\ x.j - 1 < v /\ (LowBound => x.j - 1 >= lk[s][2])
  /\ IF x.b.tag = 1 THEN TRUE ELSE ~rel[h] \/ (Exempt /\ x.j > 0)
Pins(par) == {Prev(par)}
Fresh(par, v, k, tg, pn, e) == [h |-> par.h + 1, v |-> v, k |-> k, tag |-> tg, pin |-> pn, ev |-> e, par |-> par]
(* 金丝雀证据在高度 1 的块里；作恶席的第二个变体不带，于是同高两块连方案都不同 *)
EvK(par, k) == par.h = 0 /\ k = 0
Best(s) == IF lk[s] = None THEN vc[s] ELSE IF vc[s] = None THEN lk[s] ELSE IF vc[s][2] >= lk[s][2] THEN vc[s] ELSE lk[s]
Re(c) == [b |-> c[1], j |-> IF c[3] THEN c[2] + 1 ELSE 0]
(* 世上存在过的预投证（作恶席都留着） *)
Known(par) == {c \in pc : c[1].par = par}
Proposals(par, v) == LET p == Prop(par, v)  h == par.h + 1 IN
  IF p \in Hon
  THEN {{}} \cup (IF tip[p] # par THEN {} ELSE
         IF Best(p) # None THEN {{Re(Best(p))}}
         ELSE {{[b |-> Fresh(par, v, 0, IF v = 0 \/ rel[h] THEN 1 ELSE 0, pn, EvK(par, 0)), j |-> 0]} : pn \in Pins(par)})
  ELSE LET F == {[b |-> Fresh(par, v, k, tg, pn, EvK(par, k)), j |-> 0] : k \in {0,1}, tg \in (IF v = 0 THEN {1} ELSE {0,1}), pn \in Pins(par)}
           O == {[b |-> c[1], j |-> c[2] + 1] : c \in Known(par)}
       IN {{}} \cup {{x} : x \in F \cup O} \cup {{x, y} : x \in {z \in F : z.b.k = 0}, y \in {z \in F : z.b.k = 1} \cup O}
(* 归约：没有诚实席还能在其中投票的旧高度，其 view、揭示、预投证不再影响任何动作，归零 *)
Open(tp, h) == \E s \in Hon : tp[s].h = h - 1 /\ s \in Ros(tp[s]) \cup Prev(tp[s])
KeepPc(tp, P) == {c \in P : Open(tp, c[1].h)}
Round(par) == LET h == par.h + 1  v == vw[h]  L == Legal(par, v)  A == {s \in Hon : tip[s] = par} IN
  /\ h <= MaxH /\ v <= MaxV /\ A # {} /\ ~lost
  /\ \E PS \in Proposals(par, v) :
     /\ \/ UNCHANGED <<lk, vc, pc, cc, tip>>                       (* 没有成证 *)
        \/ \E x \in PS : \E V \in SUBSET {s \in A \cap L : MayPre(s, x, h, v)} :
             /\ Count(V \cup Byz, par, v) = T                      (* 只取最小组：多持有只会让性质更易成立 *)
             /\ \E C \in SUBSET (A \cap L) : \E K \in SUBSET (A \cap L) :    (* C 签提交票即成锁；K 只得到预投证 *)
                /\ C \subseteq K
                /\ LET fin == Count(C \cup Byz, par, v) >= T IN
                   \E D \in (IF fin THEN SUBSET (A \cap L) ELSE {{}}) :      (* D 当场凑齐提交证 *)
                   /\ cc' = IF fin THEN cc \cup {x.b} ELSE cc
                   /\ tip' = [s \in Hon |-> IF s \in D THEN x.b ELSE tip[s]]
                   /\ pc' = KeepPc(tip', pc \cup {<<x.b, v>>})
                   /\ lk' = [s \in Hon |-> IF s \in D THEN None ELSE IF s \in C THEN <<x.b, v, TRUE>> ELSE lk[s]]
                   /\ vc' = [s \in Hon |-> IF s \in D THEN None ELSE IF s \in C THEN None ELSE IF s \in K THEN <<x.b, v, TRUE>> ELSE vc[s]]
     /\ vw' = [i \in Heights |-> IF ~Open(tip', i) THEN 0 ELSE IF i = h THEN v + 1 ELSE vw[i]]
     /\ \E late \in BOOLEAN :                                     (* 揭示可在任一轮末才送到 *)
          rel' = [i \in Heights |-> Open(tip', i) /\ (rel[i] \/ (i = h /\ (late \/ \E x \in PS : x.b.tag = 1)))]
  /\ UNCHANGED <<cr, lost, s0, gone>>
RECURSIVE Anc(_)
Anc(b) == IF b.h = 0 THEN {} ELSE {b} \cup Anc(b.par)
(* 休息席的进度只在它将在册时才有意义 *)
Catch(s) == \E u \in Hon : \E b \in Anc(tip[u]) : /\ b.par = tip[s] /\ ~lost /\ (s = 4 => 4 \in Ros(tip[u]))
   /\ tip' = [tip EXCEPT ![s] = b] /\ lk' = [lk EXCEPT ![s] = None] /\ vc' = [vc EXCEPT ![s] = None]
   /\ pc' = KeepPc(tip', pc) /\ vw' = [i \in Heights |-> IF Open(tip', i) THEN vw[i] ELSE 0]
   /\ rel' = [i \in Heights |-> Open(tip', i) /\ rel[i]]
   /\ UNCHANGED <<gone, cc, cr, lost, s0>>
(* 全体断电：只剩盘上的 *)
Crash ==
  /\ cr < MaxCrash /\ cr' = cr + 1
  /\ (\E s \in Hon : vc[s] # None) \/ ~(LockDur /\ CertDur /\ PinDur /\ TipDur)   (* 什么都不丢的断电等于没断 *)
  /\ LET l == [s \in Hon |-> IF ~LockDur \/ lk[s] = None THEN None ELSE <<lk[s][1], lk[s][2], lk[s][3] /\ CertDur>>] IN
       lk' = l /\ vc' = [s \in Hon |-> None]
  /\ gone' = IF PinDur THEN gone ELSE gone \cup cc \cup {c[1] : c \in pc}
  /\ lost' = (~TipDur /\ \E s \in Hon : tip[s].h > 0)
  /\ UNCHANGED <<tip, pc, cc, vw, rel, s0>>
Top == CHOOSE b \in {tip[s] : s \in Hon} : \A s \in Hon : tip[s].h <= b.h
(* 链尖证书丢失时由该高度的诚实席重签、补投凑回；须用该高度的方案 *)
CanResign == /\ Cardinality(Hon \cap Prev(Top)) >= T
             /\ BySigned \/ Top.h = 0 \/ Hash(Top) = Hash(Top.par)
Resign == lost /\ CanResign /\ lost' = FALSE /\ UNCHANGED <<tip, lk, vc, gone, pc, cc, vw, rel, cr, s0>>
Next == \/ \E par \in {tip[s] : s \in {i \in Hon : i \in Ros(tip[i]) \cup Prev(tip[i])}} : Round(par)
        \/ \E s \in Hon : Catch(s)
        \/ Crash \/ Resign
Spec == Init /\ [][Next]_vars
-----------------------------------------------------------------------------
Agreement == \A a, b \in cc : a.h = b.h => a = b
(* S-8：已终局块的完整数据在诚实席盘上。预投先落盘时，成证即有不少于 t - f 个诚实持有者（Round 里的 V）；
   不落盘时，断电那一刻已成证的块全部丢失（gone） *)
DataHeld == \A b \in cc : b \notin gone
TipOK == lost => CanResign
(* 活性的状态形式：网络一旦恢复同步，下一个诚实提议者的 view 必能终局。
   同步后诚实席互通最高预投证；它重提其中最高者（没有则新建），须全体诚实在册席都可预投、块体取得到、人数够 *)
SyncWorks == LET B == Top  R == Ros(B)  H == {s \in Hon \cap R : tip[s] = B \/ tip[s].h < B.h}
                 at == {s \in H : tip[s] = B}
                 KS == {c \in {lk[s] : s \in Hon} \cup {vc[s] : s \in Hon} : c # None /\ c[1].par = B}
                 KC == {c \in KS : c[3]} IN
  B.h < MaxH =>
   /\ Count(H, B, 0) >= T
   /\ KS # {} => LET P == IF KC # {} THEN KC ELSE KS  c == CHOOSE c \in P : \A d \in P : d[2] <= c[2] IN
        /\ \A s \in at : MayPre(s, Re(c), B.h + 1, MaxV + 1)
        /\ c[1] \notin gone
(* 只看锁：最高的锁或证能让其余诚实席让步（SyncWorks 的一部分，单列以便负控直指原因） *)
LockYield == LET KS == {c \in {lk[s] : s \in Hon} \cup {vc[s] : s \in Hon} : c # None /\ c[1].par = Top} IN
  KS # {} => \E c \in KS : \A s \in Hon : lk[s] = None \/ lk[s][1].par # Top \/ lk[s][1] = c[1] \/ (c[3] /\ c[2] >= lk[s][2])
(* 反向核对用：三个高度确能全部终局且哈希腿已生效 *)
Reach == ~(\E b \in cc : b.h = MaxH /\ Hash(b.par) /\ cr = MaxCrash /\ 4 \in Ros(b.par))
=============================================================================
