----------------------------- MODULE PinMaturity -----------------------------
(* 12 §2.3–§2.5：钉住、成熟期、凭厂商报告的跨度量继承、闩 X、停链。记录即机密执行机（组件 3）的钉住记录。
   UseLastReport = TRUE  为现行规则（12.2.14）；
   UseLastReport = FALSE 为负控：成熟式不看最近一次依赖报告的时刻。 *)
EXTENDS Naturals, FiniteSets
CONSTANTS Nodes,          \* 组件记录的主体
          Gen,            \* 创世节点
          Meas,           \* 度量
          P,              \* 成熟期（活动纪元）
          MaxT,           \* 墙钟上界
          Sunset,         \* 日期触发的墙钟时刻
          UseLastReport
ASSUME Gen \subseteq Nodes /\ P \in Nat \ {0}

VARIABLES t,        \* 墙钟小时
          act,      \* 活动纪元：只在出块的小时前进（10.2.8）
          up,       \* 链是否在出块
          X, xat,   \* 闩 X 与其置位纪元（未置位为 Inf）
          white,    \* 在列度量
          rec,      \* 钉住记录
          real,     \* 幽灵：该组件是否确在真 TEE 内
          crqc, crqcAct   \* 幽灵：对手是否已有量子机、取得时的活动纪元
vars == <<t, act, up, X, xat, white, rec, real, crqc, crqcAct>>

Inf  == MaxT + P + 2
M0   == CHOOSE m \in Meas : TRUE
NoRec  == [st |-> "none",   meas |-> M0, at |-> 0, lr |-> 0, gen |-> FALSE, inh |-> FALSE]
GenRec == [st |-> "pinned", meas |-> M0, at |-> 0, lr |-> 0, gen |-> TRUE,  inh |-> FALSE]

Init == /\ t = 0 /\ act = 0 /\ up = TRUE /\ X = FALSE /\ xat = Inf /\ white = Meas
        /\ rec  = [n \in Nodes |-> IF n \in Gen THEN GenRec ELSE NoRec]
        /\ real = [n \in Nodes |-> n \in Gen]
        /\ crqc = FALSE /\ crqcAct = Inf

Mature(n) ==
    /\ rec[n].st = "pinned"
    /\ (rec[n].gen \/ act >= rec[n].at + P)
    /\ IF UseLastReport
       THEN (rec[n].lr = 0 \/ rec[n].lr + P < xat)
       ELSE (rec[n].gen \/ rec[n].at + P < xat)
ConfOk(n) == Mature(n) /\ rec[n].meas \in white

Tick    == /\ t < MaxT /\ t' = t + 1 /\ act' = IF up THEN act + 1 ELSE act
           /\ UNCHANGED <<up, X, xat, white, rec, real, crqc, crqcAct>>
Halt    == up  /\ up' = FALSE /\ UNCHANGED <<t, act, X, xat, white, rec, real, crqc, crqcAct>>
Resume  == ~up /\ up' = TRUE  /\ UNCHANGED <<t, act, X, xat, white, rec, real, crqc, crqcAct>>
GetCRQC == ~crqc /\ crqc' = TRUE /\ crqcAct' = act
           /\ UNCHANGED <<t, act, up, X, xat, white, rec, real>>
\* 交易置位：x_at = active + 1；日期置位：x_at = active（10 §3.2）
SetXTx   == up /\ ~X /\ X' = TRUE /\ xat' = act + 1
            /\ UNCHANGED <<t, act, up, white, rec, real, crqc, crqcAct>>
SetXDate == up /\ ~X /\ t >= Sunset /\ X' = TRUE /\ xat' = act
            /\ UNCHANGED <<t, act, up, white, rec, real, crqc, crqcAct>>
Delist(m) == up /\ m \in white /\ Cardinality(white) > 1 /\ white' = white \ {m}
             /\ UNCHANGED <<t, act, up, X, xat, rec, real, crqc, crqcAct>>

\* 首钉 / 重钉。有量子机者可伪造报告（honest = FALSE）。创世后首个活动纪元不收（12.2.10）。
Pin(n, m, honest) ==
    /\ up /\ ~X /\ act >= 1 /\ m \in white /\ (honest \/ crqc)
    /\ rec'  = [rec EXCEPT ![n] = [st |-> "pinned", meas |-> m, at |-> act, lr |-> act,
                                   gen |-> FALSE, inh |-> FALSE]]
    /\ real' = [real EXCEPT ![n] = honest]
    /\ UNCHANGED <<t, act, up, X, xat, white, crqc, crqcAct>>

\* 换版本：现行持钥机签名 + 同芯片的新报告 => 继承 pinned_at 与豁免位，last_report_at 取当前。
\* 持钥机不核后继的真伪；有量子机的运营者可用伪造报告把资格转到假机器（复核 B-8）。
Upgrade(n, m, honest) ==
    /\ up /\ ~X /\ act >= 1 /\ rec[n].st = "pinned" /\ m \in white /\ m # rec[n].meas
    /\ (honest \/ crqc)
    /\ rec'  = [rec EXCEPT ![n].meas = m, ![n].lr = act, ![n].inh = TRUE]
    /\ real' = [real EXCEPT ![n] = honest]
    /\ UNCHANGED <<t, act, up, X, xat, white, crqc, crqcAct>>

\* X 之后换版本，或任何时候放弃钉住
Unpin(n) == /\ up /\ rec[n].st = "pinned"
            /\ rec' = [rec EXCEPT ![n].st = "unpinned"]
            /\ UNCHANGED <<t, act, up, X, xat, white, real, crqc, crqcAct>>

Next == \/ Tick \/ Halt \/ Resume \/ GetCRQC \/ SetXTx \/ SetXDate
        \/ \E m \in Meas : Delist(m)
        \/ \E n \in Nodes, m \in Meas, h \in BOOLEAN : Pin(n, m, h) \/ Upgrade(n, m, h)
        \/ \E n \in Nodes : Unpin(n)
Spec == Init /\ [][Next]_vars

(* ---- 性质 ---- *)
\* 主性质：X 之后被判可收机密却不在真 TEE 内的组件，其对手须在 X 之前秘密持有量子机超过 P
Safety == \A n \in Nodes : (X /\ ConfOk(n) /\ ~real[n]) => crqcAct + P < xat
\* X 之前：凭伪造报告首钉的假组件须等满 P
PreXFirstPin == \A n \in Nodes :
    (~X /\ ConfOk(n) /\ ~real[n] /\ ~rec[n].inh) => crqcAct + P <= act
\* 已知残余的见证（应当不成立）：X 之前，继承可立即把已成熟资格转到假机器
PreXNoFakeAtAll == \A n \in Nodes : (~X /\ ConfOk(n) /\ ~real[n]) => crqcAct + P <= act
\* X 置位时未满者永不成熟
LateNeverMature == \A n \in Nodes :
    (X /\ rec[n].st = "pinned" /\ ~rec[n].gen /\ rec[n].at + P >= xat) => ~Mature(n)
\* 创世记录（未再依赖新报告）的豁免不受 X 影响
GenExempt == \A n \in Gen :
    (rec[n].st = "pinned" /\ rec[n].gen /\ rec[n].lr = 0) => Mature(n)
WhiteOnly == \A n \in Nodes : ConfOk(n) => rec[n].meas \in white
XMonotone   == [][X => (X' /\ xat' = xat)]_vars
NoPinAfterX == [][X => \A n \in Nodes : rec'[n].lr = rec[n].lr /\ rec'[n].at = rec[n].at]_vars
=============================================================================
