------------------------- MODULE GuardianDispersal -------------------------
\* 规格 15（守卫者分散存储）V0.2.0 的安全模型（乙部分；注释里的条号是该版本的）。
\* 一个“段”在模型里即一个高度单元：盖章组 Group 收齐完整数据后盖章（15 / 21 的缩小版），
\* 封段后各列现任持有者取条、出持有收据；确认列数达门限后水位推进；删除须复查删除当时的状态。
\* 开关（全 TRUE = 规格规则；置 FALSE = 负控）：
\*   StampNeedsFull  诚实席盖章前须本人持完整数据（15.2.1）
\*   SealNeedsFull   封段须有门限个组员能由完整数据重算（15.2.22）
\*   DropNeedsDisp   删全副本须水位已覆盖（15.2.36 ①）
\*   Live            删全副本 / 删条须复查当前确认列数（15.2.36 ③、15.2.37）
\*   UGate           U 低于停删线时不推进、不删除（15.2.27）
\*   Overwrite       同一 (段, 列) 只留最新一份收据（15.2.33）
\*   HolderOnly      只有现任持有者的收据被接受（15.2.32）
EXTENDS Naturals, FiniteSets
CONSTANTS Nodes, Byz, Group, Cols, K, QStamp, QConf, MaxSeg, MaxEpoch, Table,
          CrashMax, HotCrashMax, AwayMax, UFlipMax, CrashOnlyBeforeDrop,
          StampNeedsFull, SealNeedsFull, DropNeedsDisp, Live, UGate, Overwrite, HolderOnly
Segs   == 1..MaxSeg
Honest == Nodes \ Byz
VARIABLES full,     \* full[n]    诚实节点 n 持完整数据的段
          stamped,  \* stamped[s] 已对 s 盖章的组员
          sealed,   \* 已封的段
          strips,   \* strips[n]  诚实节点 n 持有的 <<段, 列>>
          rcpt,     \* 有效持有收据 <<段, 列, 节点>>
          ep,       \* 列表期
          disp,     \* 分散水位
          away,     \* 离席而未满宽限的节点
          uok,      \* 合格身份数是否不低于停删线
          crashes, hotCrashes, aways, uflips,
          dropped,  \* 历史：发生过删除
          lowDrop   \* 历史：uok 为假时发生过删除或推进
vars == <<full, stamped, sealed, strips, rcpt, ep, disp, away, uok,
          crashes, hotCrashes, aways, uflips, dropped, lowDrop>>

Holder(c)   == Table[ep][c]
Seated(n)   == \E c \in Cols : Holder(c) = n
Conf(s, c)  == <<s, c, Holder(c)>> \in rcpt /\ Holder(c) \notin away
Count(s)    == Cardinality({c \in Cols : Conf(s, c)})
Durable(s)  == Cardinality(stamped[s]) >= QStamp
ColsHeld(s) == {c \in Cols : \E m \in Honest : <<s, c>> \in strips[m]}
Avail(s)    == (\E m \in Honest : s \in full[m]) \/ Cardinality(ColsHeld(s)) >= K
UOk         == UGate => uok

Init == /\ full = [n \in Honest |-> {}] /\ stamped = [s \in Segs |-> {}] /\ sealed = {}
        /\ strips = [n \in Honest |-> {}] /\ rcpt = {} /\ ep = 1 /\ disp = 0
        /\ away = {} /\ uok = TRUE /\ crashes = 0 /\ hotCrashes = 0 /\ aways = 0 /\ uflips = 0
        /\ dropped = FALSE /\ lowDrop = FALSE

Ingest(n, s) ==
    /\ n \in Group \cap Honest /\ s \notin full[n] /\ s \notin sealed /\ n \notin stamped[s]
    /\ full' = [full EXCEPT ![n] = @ \cup {s}]
    /\ UNCHANGED <<stamped, sealed, strips, rcpt, ep, disp, away, uok,
                   crashes, hotCrashes, aways, uflips, dropped, lowDrop>>

Stamp(n, s) ==
    /\ n \in Group /\ n \notin stamped[s]
    /\ (IF n \in Byz THEN TRUE ELSE (StampNeedsFull => s \in full[n]))
    /\ stamped' = [stamped EXCEPT ![s] = @ \cup {n}]
    /\ UNCHANGED <<full, sealed, strips, rcpt, ep, disp, away, uok,
                   crashes, hotCrashes, aways, uflips, dropped, lowDrop>>

Seal(s) ==
    /\ s \notin sealed /\ Durable(s)
    /\ (SealNeedsFull =>
          Cardinality({n \in Group : IF n \in Byz THEN TRUE ELSE s \in full[n]}) >= QStamp)
    /\ sealed' = sealed \cup {s}
    /\ UNCHANGED <<full, stamped, strips, rcpt, ep, disp, away, uok,
                   crashes, hotCrashes, aways, uflips, dropped, lowDrop>>

Fetch(n, s, c) ==
    /\ n \in Honest /\ s \in sealed /\ n = Holder(c) /\ <<s, c>> \notin strips[n] /\ Avail(s)
    /\ strips' = [strips EXCEPT ![n] = @ \cup {<<s, c>>}]
    /\ UNCHANGED <<full, stamped, sealed, rcpt, ep, disp, away, uok,
                   crashes, hotCrashes, aways, uflips, dropped, lowDrop>>

Receipt(n, s, c) ==
    /\ s \in sealed /\ <<s, c, n>> \notin rcpt
    /\ IF HolderOnly THEN n = Holder(c) ELSE Seated(n)
    /\ (IF n \in Byz THEN TRUE ELSE <<s, c>> \in strips[n])
    /\ rcpt' = IF Overwrite
               THEN {r \in rcpt : ~(r[1] = s /\ r[2] = c)} \cup {<<s, c, n>>}
               ELSE rcpt \cup {<<s, c, n>>}
    /\ UNCHANGED <<full, stamped, sealed, strips, ep, disp, away, uok,
                   crashes, hotCrashes, aways, uflips, dropped, lowDrop>>

Advance(s) ==
    /\ s = disp + 1 /\ s \in sealed /\ Count(s) >= QConf /\ UOk
    /\ disp' = s /\ lowDrop' = (lowDrop \/ ~uok)
    /\ UNCHANGED <<full, stamped, sealed, strips, rcpt, ep, away, uok,
                   crashes, hotCrashes, aways, uflips, dropped>>

DropFull(n, s) ==
    /\ n \in Honest /\ s \in full[n]
    /\ (DropNeedsDisp => s <= disp)
    /\ (Live => (Count(s) >= QConf /\ UOk))
    /\ \A c \in Cols : n = Holder(c) => <<s, c>> \in strips[n]
    /\ full' = [full EXCEPT ![n] = @ \ {s}]
    /\ dropped' = TRUE /\ lowDrop' = (lowDrop \/ ~uok)
    /\ UNCHANGED <<stamped, sealed, strips, rcpt, ep, disp, away, uok,
                   crashes, hotCrashes, aways, uflips>>

DropStrip(n, s, c) ==
    /\ n \in Honest /\ <<s, c>> \in strips[n] /\ n # Holder(c) /\ Conf(s, c)
    /\ (Live => (Count(s) >= QConf /\ UOk))
    /\ strips' = [strips EXCEPT ![n] = @ \ {<<s, c>>}]
    /\ dropped' = TRUE /\ lowDrop' = (lowDrop \/ ~uok)
    /\ UNCHANGED <<full, stamped, sealed, rcpt, ep, disp, away, uok,
                   crashes, hotCrashes, aways, uflips>>

\* 列表重算（离席满宽限、退出、加入）。收据不随之清除：是否仍有效由 Conf 按现任持有者判定。
Rotate ==
    /\ ep < MaxEpoch /\ ep' = ep + 1
    /\ away' = {n \in away : \E c \in Cols : Table[ep + 1][c] = n}
    /\ UNCHANGED <<full, stamped, sealed, strips, rcpt, disp, uok,
                   crashes, hotCrashes, aways, uflips, dropped, lowDrop>>

\* 列持有者丢盘。诚实客户端发现后撤回自己的收据（15.2.34）。
Crash(n) ==
    /\ n \in Honest /\ crashes < CrashMax /\ strips[n] # {}
    /\ (CrashOnlyBeforeDrop => ~dropped)
    /\ crashes' = crashes + 1
    /\ strips' = [strips EXCEPT ![n] = {}]
    /\ rcpt' = {r \in rcpt : r[3] # n}
    /\ UNCHANGED <<full, stamped, sealed, ep, disp, away, uok,
                   hotCrashes, aways, uflips, dropped, lowDrop>>

\* 持完整数据的组员丢盘（入账假设内的预算）。
CrashHot(n) ==
    /\ n \in Honest /\ hotCrashes < HotCrashMax /\ full[n] # {}
    /\ hotCrashes' = hotCrashes + 1
    /\ full' = [full EXCEPT ![n] = {}]
    /\ UNCHANGED <<stamped, sealed, strips, rcpt, ep, disp, away, uok,
                   crashes, aways, uflips, dropped, lowDrop>>

GoAway(n) ==
    /\ aways < AwayMax /\ Seated(n) /\ n \notin away
    /\ away' = away \cup {n} /\ aways' = aways + 1
    /\ UNCHANGED <<full, stamped, sealed, strips, rcpt, ep, disp, uok,
                   crashes, hotCrashes, uflips, dropped, lowDrop>>

Return(n) ==
    /\ n \in away /\ away' = away \ {n}
    /\ UNCHANGED <<full, stamped, sealed, strips, rcpt, ep, disp, uok,
                   crashes, hotCrashes, aways, uflips, dropped, lowDrop>>

UFlip ==
    /\ uflips < UFlipMax /\ uok' = ~uok /\ uflips' = uflips + 1
    /\ UNCHANGED <<full, stamped, sealed, strips, rcpt, ep, disp, away,
                   crashes, hotCrashes, aways, dropped, lowDrop>>

Next == \/ \E n \in Honest, s \in Segs : Ingest(n, s) \/ DropFull(n, s)
        \/ \E n \in Nodes, s \in Segs : Stamp(n, s)
        \/ \E s \in Segs : Seal(s) \/ Advance(s)
        \/ \E n \in Honest, s \in Segs, c \in Cols : Fetch(n, s, c) \/ DropStrip(n, s, c)
        \/ \E n \in Nodes, s \in Segs, c \in Cols : Receipt(n, s, c)
        \/ Rotate
        \/ \E n \in Honest : Crash(n) \/ CrashHot(n)
        \/ \E n \in Nodes : GoAway(n) \/ Return(n)
        \/ UFlip

Spec == Init /\ [][Next]_vars

\* ---- 不变量 ----
NoLoss           == \A s \in Segs : Durable(s) => Avail(s)                     \* I-7
SealMeansDurable == \A s \in sealed : Durable(s)                               \* I-3
DispSealed       == \A s \in 1..disp : s \in sealed                            \* I-4 的前半
ReceiptTruth     == \A r \in rcpt :                                            \* I-6 的依据
                      (r[3] \in Honest /\ r[3] = Holder(r[2])) => <<r[1], r[2]>> \in strips[r[3]]
NoDropWhenLow    == ~lowDrop                                                   \* I-8
\* ---- 可达性（预期被违反）----
Progress      == disp < MaxSeg
DeleteReached == ~dropped
=============================================================================
