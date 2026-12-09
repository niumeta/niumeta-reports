------------------------------ MODULE VoteLock ------------------------------
(* 08 §2.1、§2.4：单高度两轮混合投票、高度锁、重启。
   Durable = TRUE：锁与本席票先落盘后签，重启不丢；FALSE：负控，只在内存。
   Back：本机时钟可被拨回一个 view。High：没有在更高 view 预投过才签提交票（08a.2.10 第三项）。
   ViewEq：提案的 view 须等于本席的 view；FALSE = 附证重提不比对（08a.2.4 第一件事去掉）。
   Need / Broken：证书所需的腿 / 已失守的腿。{"c"} 经典、{"p"} 后量子、{"h"} 哈希。 *)
EXTENDS Naturals, FiniteSets
CONSTANTS Seats, Byz, T, Blocks, MaxView, Broken, Need, None, Durable, MaxRestart, Back, High, ViewEq
Views == 0..MaxView
Honest == Seats \ Byz
VARIABLES sp, sc, kp, kc, view, rst
(* sp / sc：世上已存在的诚实票（一经签出不可收回，可多张）；kp / kc：本席记得的票；view：本席 view *)
vars == <<sp, sc, kp, kc, view, rst>>
Leg(S, l, s, v, b) == IF s \in Byz \/ l \in Broken THEN TRUE ELSE <<s, v, b>> \in S
Cert(S, v, b) == Cardinality({s \in Seats : \A l \in Need : Leg(S, l, s, v, b)}) >= T
Blank == [v \in Views |-> None]
Init == /\ sp = {} /\ sc = {} /\ kp = [s \in Honest |-> Blank] /\ kc = [s \in Honest |-> Blank]
        /\ view = [s \in Honest |-> 0] /\ rst = 0
LockViews(s) == {v \in Views : kc[s][v] # None}
Max(S) == CHOOSE x \in S : \A y \in S : y <= x
MayPre(s, v, b) == IF LockViews(s) = {} THEN TRUE
                   ELSE LET k == Max(LockViews(s)) IN
                        kc[s][k] = b \/ (\E u \in Views : u >= k /\ u < v /\ Cert(sp, u, b))
Prevote(s, b) == \E v \in (IF ViewEq THEN {view[s]} ELSE {w \in Views : w = view[s] \/ (w > view[s] /\ \E u \in Views : u < w /\ Cert(sp, u, b))}) :
   /\ kp[s][v] \in {None, b} /\ <<s, v, b>> \notin sp /\ MayPre(s, v, b)
   /\ sp' = sp \cup {<<s, v, b>>} /\ kp' = [kp EXCEPT ![s][v] = b] /\ UNCHANGED <<sc, kc, view, rst>>
Commit(s, b) == LET v == view[s] IN
   /\ kc[s][v] \in {None, b} /\ <<s, v, b>> \notin sc /\ Cert(sp, v, b)
   /\ High => \A w \in Views : w > v => kp[s][w] = None
   /\ \A k \in LockViews(s) : k <= v
   /\ sc' = sc \cup {<<s, v, b>>} /\ kc' = [kc EXCEPT ![s][v] = b] /\ UNCHANGED <<sp, kp, view, rst>>
Advance(s) == view[s] < MaxView /\ view' = [view EXCEPT ![s] = @ + 1] /\ UNCHANGED <<sp, sc, kp, kc, rst>>
SetBack(s) == Back /\ view[s] > 0 /\ view' = [view EXCEPT ![s] = @ - 1] /\ UNCHANGED <<sp, sc, kp, kc, rst>>
Restart(s) == /\ rst < MaxRestart /\ rst' = rst + 1 /\ UNCHANGED <<sp, sc, view>>
              /\ IF Durable THEN UNCHANGED <<kp, kc>>
                 ELSE kp' = [kp EXCEPT ![s] = Blank] /\ kc' = [kc EXCEPT ![s] = Blank]
Next == \E s \in Honest : Advance(s) \/ SetBack(s) \/ Restart(s) \/ \E b \in Blocks : Prevote(s, b) \/ Commit(s, b)
Spec == Init /\ [][Next]_vars
Agreement == \A v, w \in Views : \A a, b \in Blocks : (Cert(sc, v, a) /\ Cert(sc, w, b)) => a = b
(* 诚实席永不产生可罚双签 *)
NoSelfEquiv == \A s \in Honest : \A v \in Views : \A a, b \in Blocks :
     /\ (<<s, v, a>> \in sp /\ <<s, v, b>> \in sp) => a = b
     /\ (<<s, v, a>> \in sc /\ <<s, v, b>> \in sc) => a = b
(* 没有人被骗去预投尚未到来的 view；否则此前各 view 它都不得签提交票，该高度出不了块 *)
NoAhead == ~Back => \A s \in Honest : \A w \in Views : w > view[s] => kp[s][w] = None
=============================================================================
