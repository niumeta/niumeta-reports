----------------------------- MODULE PrefixCover -----------------------------
\* 规格 15 V0.4.0 甲部分：创世期没有存档确认、盖章组不重抽时，
\* “某高度自己的组凑不齐门限”怎样靠更高高度的盖章组以前缀覆盖，
\* 以及专家侧“留到入账”（08.2.16）与守卫者取数（15.2.14）的衔接。
\* 开关（全 TRUE = 规格规则；置 FALSE = 负控）：
\*   PrefixSelfHold  签 S 的诚实席对上次已提交盖章之后直到 S 的每个高度都本人持有（15.2.5）
\*   ExpertRetain    专家把完整数据留到该高度被已提交盖章覆盖（08.2.16）
\*   FetchFromExpert 未入账高度可向留存它的专家席取（15.2.14）
EXTENDS Naturals, FiniteSets
CONSTANTS Guards, Byz, Offline, Group, MaxH, QStamp, CrashMax,
          PrefixSelfHold, ExpertRetain, FetchFromExpert
Heights == 1..MaxH
Honest  == Guards \ Byz
Online  == Honest \ Offline
VARIABLES held,      \* held[g]   诚实守卫者 g 本机持有并验过的高度
          expertHas, \* 专家盘上仍留存的高度（全部高度都已终局）
          stamps,    \* stamps[S] 对 S 盖章的席
          wm,        \* 已提交盖章水位（入账）
          crashes
vars == <<held, expertHas, stamps, wm, crashes>>

Init == /\ held = [g \in Honest |-> {}] /\ expertHas = Heights
        /\ stamps = [h \in Heights |-> {}] /\ wm = 0 /\ crashes = 0

\* 专家向该高度盖章组送完整数据
Send(g, h) == /\ g \in Online \cap Group[h] /\ h \in expertHas /\ h \notin held[g]
              /\ held' = [held EXCEPT ![g] = @ \cup {h}]
              /\ UNCHANGED <<expertHas, stamps, wm, crashes>>
\* 组外取数：向任一已持有的守卫者取
FetchG(g, h) == /\ g \in Online /\ h \notin held[g] /\ \E m \in Honest : h \in held[m]
                /\ held' = [held EXCEPT ![g] = @ \cup {h}]
                /\ UNCHANGED <<expertHas, stamps, wm, crashes>>
\* 未入账高度：须为它盖章的席（含以前缀覆盖它的更高高度的组员）向专家取
FetchE(g, h) == /\ FetchFromExpert /\ g \in Online /\ h \notin held[g] /\ h > wm /\ h \in expertHas
                /\ \E s \in Heights : s >= h /\ g \in Group[s]
                /\ held' = [held EXCEPT ![g] = @ \cup {h}]
                /\ UNCHANGED <<expertHas, stamps, wm, crashes>>
Stamp(g, s) == /\ g \in Group[s] /\ g \notin stamps[s] /\ s > wm
               /\ IF g \in Byz THEN TRUE
                  ELSE /\ g \in Online
                       /\ s \in held[g]
                       /\ (PrefixSelfHold => \A h \in (wm + 1)..s : h \in held[g])
               /\ stamps' = [stamps EXCEPT ![s] = @ \cup {g}]
               /\ UNCHANGED <<held, expertHas, wm, crashes>>
Commit(s) == /\ s > wm /\ Cardinality(stamps[s]) >= QStamp /\ wm' = s
             /\ UNCHANGED <<held, expertHas, stamps, crashes>>
ExpertDrop(h) == /\ h \in expertHas /\ (ExpertRetain => h <= wm)
                 /\ expertHas' = expertHas \ {h}
                 /\ UNCHANGED <<held, stamps, wm, crashes>>
Crash(g) == /\ g \in Honest /\ held[g] # {} /\ crashes < CrashMax
            /\ held' = [held EXCEPT ![g] = {}] /\ crashes' = crashes + 1
            /\ UNCHANGED <<expertHas, stamps, wm>>

Next == \/ \E g \in Honest, h \in Heights : Send(g, h) \/ FetchG(g, h) \/ FetchE(g, h)
        \/ \E g \in Guards, s \in Heights : Stamp(g, s)
        \/ \E s \in Heights : Commit(s) \/ ExpertDrop(s)
        \/ \E g \in Honest : Crash(g)
Spec == Init /\ [][Next]_vars

\* 任一已终局高度的完整数据总在某处：诚实守卫者盘上，或专家盘上
NoLoss   == \A h \in Heights : (\E g \in Honest : h \in held[g]) \/ h \in expertHas
\* 已入账 ⇒ 至少一名诚实守卫者持有（丢盘预算内）
Booked   == \A h \in 1..wm : \E g \in Honest : h \in held[g]
\* 可达性（预期被违反）：水位能越过“自己的组凑不齐”的高度
Covered  == wm < MaxH
=============================================================================
