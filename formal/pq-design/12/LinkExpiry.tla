------------------------------ MODULE LinkExpiry ------------------------------
(* 12 link_ok 的到期口径与 09.2.12 的现场出示。两个开关：
     ExpireByTime = TRUE  链路资格同时按块头时间到期（V1.0.0；复核 B-6）
     LiveLane     = FALSE 记录过期者不得在连接上现场出示日证明 *)
EXTENDS Naturals, FiniteSets
CONSTANTS Seats, Thresh, TTL, MaxT, ExpireByTime, LiveLane
VARIABLES t, outage,
          vh,     \* 日证明按块高的剩余有效量
          vt      \* 按块头时间的剩余有效量
vars == <<t, outage, vh, vt>>
Init == t = 0 /\ outage = FALSE /\ vh = [s \in Seats |-> TTL] /\ vt = [s \in Seats |-> TTL]
Dec(n) == IF n > 0 THEN n - 1 ELSE 0
RecOk(s)  == vh[s] > 0 /\ (~ExpireByTime \/ vt[s] > 0)
LinkOk(s) == RecOk(s) \/ LiveLane
CanProduce == ~outage /\ Cardinality({s \in Seats : LinkOk(s)}) >= Thresh
\* 一小时一块的抽象：出块则块高与时间同进，不出块只有时间走
Tick == /\ t < MaxT /\ t' = t + 1
        /\ vt' = [s \in Seats |-> Dec(vt[s])]
        /\ vh' = IF CanProduce THEN [s \in Seats |-> Dec(vh[s])] ELSE vh
        /\ UNCHANGED outage
\* 新日证明须入块
Renew(s) == /\ CanProduce
            /\ vh' = [vh EXCEPT ![s] = TTL] /\ vt' = [vt EXCEPT ![s] = TTL]
            /\ UNCHANGED <<t, outage>>
Outage  == ~outage /\ outage' = TRUE  /\ UNCHANGED <<t, vh, vt>>
Recover == outage  /\ outage' = FALSE /\ UNCHANGED <<t, vh, vt>>
Next == Tick \/ Outage \/ Recover \/ \E s \in Seats : Renew(s)
Spec == Init /\ [][Next]_vars
\* 外因消失后链必能出块：到期规则自身不得把链锁死
NoSelfLock == ~outage => CanProduce
=============================================================================
