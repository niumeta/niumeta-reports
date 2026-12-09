------------------------------ MODULE Conveyor ------------------------------
(* 08a §2.5 换届：每块换出在席最久者、换入一名就绪的休息席，没有闸。
   池中一批机器同一刻掉线；掉线者的脉冲还新鲜 F 块，其间仍可能被换入（抽签结果任意）。
   RA = 本高度名册，RB = 下一高度名册（已承诺），都按在席先后。掉线之前一切对称，所以从掉线当刻起算。
   性质：链只要没停，掉线后第 F + n + 2 个高度起名册里没有死机。
   开关：Fifo 换出在席最久者（FALSE = 任意）；Fresh 脉冲会过期 *)
EXTENDS Naturals, FiniteSets, Sequences
CONSTANTS P, N, T, F, Fifo, Fresh
VARIABLES RA, RB, dead, age
vars == <<RA, RB, dead, age>>
Pool == 1..P
Ran(q) == {q[i] : i \in DOMAIN q}
Id == [i \in 1..N |-> i]
Init == /\ RA = Id /\ RB \in {Id, Append(Tail(Id), N + 1)} /\ age = 0
        /\ dead \in {K \in SUBSET Pool : K # {} /\ Cardinality(K \cap Ran(RA)) <= N - T /\ P - Cardinality(K) >= N}
Live(q) == Cardinality(Ran(q) \ dead)
Cand == {q \in Pool \ Ran(RB) : q \notin dead \/ ~Fresh \/ age < F}
Drop(q, i) == SubSeq(q, 1, i - 1) \o SubSeq(q, i + 1, Len(q))
Bound == F + N + 2
Block == /\ Live(RA) >= T /\ RA' = RB /\ age' = (IF age > Bound THEN age ELSE age + 1) /\ UNCHANGED dead
         /\ IF Cand = {} THEN RB' = RB
            ELSE \E q \in Cand : \E i \in (IF Fifo THEN {1} ELSE 1..N) : RB' = Append(Drop(RB, i), q)
Spec == Init /\ [][Block]_vars
Healed == age >= Bound => Ran(RA) \cap dead = {}
(* 反向核对：确有停链（容错只有 n - t，同时掉线过多时挡不住） *)
NeverHalts == Live(RA) >= T
=============================================================================
