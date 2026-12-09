------------------------------ MODULE SeatRekey ------------------------------
(* 12 §2.4 与 §2.12：持钥机换代的两步确认（12.2.62，仅形态甲）、无背书换钥的停投期、同一委员会至多一席在换、
   停链后装修复版。三个开关各对应一条规则，关掉即为负控：
     KeysInKeyVM = FALSE  身份钥随主程序度量封印（V1.0.0；复核 B-7）
     TwoStep     = FALSE  交接入块即切换（V1.0.0；复核 I-9）
     OneAtATime  = FALSE  不限同时在换的席数 *)
EXTENDS Naturals, FiniteSets
CONSTANTS Seats, Thresh,
          D,          \* 无背书换钥的停投期（活动纪元）
          TO,         \* 待确认后继的时限
          MaxT, MaxCrash,
          Stolen,     \* controller 钥被盗的席位
          KeysInKeyVM, TwoStep, OneAtATime
ASSUME Stolen \subseteq Seats /\ Cardinality(Seats) > Thresh

VARIABLES t,
          kOk,      \* 现行投票钥是否有可用的持有者
          crashed,  \* 环境故障：持钥机损毁（非协议动作所致）
          pend,     \* 待确认后继："none" / "good" / "bad"（新持钥机是否起得来）
          pendT, susp,
          bug       \* 在列主程序版本有缺陷，全体崩溃，等修复版
vars == <<t, kOk, crashed, pend, pendT, susp, bug>>

Init == /\ t = 0 /\ bug = FALSE
        /\ kOk = [s \in Seats |-> TRUE] /\ crashed = [s \in Seats |-> FALSE]
        /\ pend = [s \in Seats |-> "none"]
        /\ pendT = [s \in Seats |-> 0] /\ susp = [s \in Seats |-> 0]

Changing(s) == pend[s] # "none" \/ susp[s] > 0
CanVote(s)  == kOk[s] /\ susp[s] = 0
CanProduce  == ~bug /\ Cardinality({s \in Seats : CanVote(s)}) >= Thresh
Free(s)     == ~OneAtATime \/ \A o \in Seats \ {s} : ~Changing(o)
Dec(n)      == IF n > 0 THEN n - 1 ELSE 0

\* 等待一律按活动纪元计：不出块则不走
Tick == /\ t < MaxT /\ t' = t + 1
        /\ IF CanProduce
           THEN /\ susp'  = [s \in Seats |-> Dec(susp[s])]
                /\ pendT' = [s \in Seats |-> IF pend[s] = "none" THEN 0
                                             ELSE IF pendT[s] < TO THEN pendT[s] + 1 ELSE TO]
           ELSE UNCHANGED <<susp, pendT>>
        /\ UNCHANGED <<kOk, crashed, pend, bug>>

\* 旧持钥机背书的换代
StartHandover(s, good) ==
    /\ CanProduce /\ kOk[s] /\ ~Changing(s) /\ Free(s)
    /\ IF TwoStep
       THEN /\ pend'  = [pend EXCEPT ![s] = IF good THEN "good" ELSE "bad"]
            /\ pendT' = [pendT EXCEPT ![s] = 0]
            /\ UNCHANGED kOk
       ELSE /\ kOk' = [kOk EXCEPT ![s] = good]
            /\ UNCHANGED <<pend, pendT>>
    /\ UNCHANGED <<t, crashed, susp, bug>>
\* 新持钥机以新钥确认：切换
Confirm(s) ==
    /\ CanProduce /\ pend[s] = "good"
    /\ pend' = [pend EXCEPT ![s] = "none"] /\ pendT' = [pendT EXCEPT ![s] = 0]
    /\ kOk' = [kOk EXCEPT ![s] = TRUE] /\ crashed' = [crashed EXCEPT ![s] = FALSE]
    /\ UNCHANGED <<t, susp, bug>>
\* 旧钥撤回，或逾期：恢复原记录
Rollback(s) ==
    /\ CanProduce /\ pend[s] # "none" /\ (kOk[s] \/ pendT[s] >= TO)
    /\ pend' = [pend EXCEPT ![s] = "none"] /\ pendT' = [pendT EXCEPT ![s] = 0]
    /\ UNCHANGED <<t, kOk, crashed, susp, bug>>
\* 无背书换钥：钥丢了的运营者，或偷到 controller 钥的人
Unendorsed(s) ==
    /\ CanProduce /\ (~kOk[s] \/ s \in Stolen) /\ ~Changing(s) /\ Free(s)
    /\ kOk' = [kOk EXCEPT ![s] = TRUE] /\ crashed' = [crashed EXCEPT ![s] = FALSE]
    /\ susp' = [susp EXCEPT ![s] = D]
    /\ UNCHANGED <<t, pend, pendT, bug>>
Crash(s) ==
    /\ ~crashed[s] /\ Cardinality({x \in Seats : crashed[x]}) < MaxCrash
    /\ crashed' = [crashed EXCEPT ![s] = TRUE] /\ kOk' = [kOk EXCEPT ![s] = FALSE]
    /\ UNCHANGED <<t, pend, pendT, susp, bug>>
BugHalt    == ~bug /\ bug' = TRUE /\ UNCHANGED <<t, kOk, crashed, pend, pendT, susp>>
\* 各席装修复版（主程序度量改变）
FixRelease == /\ bug /\ bug' = FALSE
              /\ kOk' = IF KeysInKeyVM THEN kOk ELSE [s \in Seats |-> FALSE]
              /\ UNCHANGED <<t, crashed, pend, pendT, susp>>

Next == \/ Tick \/ BugHalt \/ FixRelease
        \/ \E s \in Seats : \/ Confirm(s) \/ Rollback(s) \/ Unendorsed(s) \/ Crash(s)
                            \/ \E g \in BOOLEAN : StartHandover(s, g)
Spec == Init /\ [][Next]_vars

(* ---- 性质 ---- *)
NoCrash == \A s \in Seats : ~crashed[s]
\* 没有环境故障时，协议允许的任何换钥、坏升级、被盗 controller、修复版发布都不使链停
QuorumKept == (~bug /\ NoCrash) => CanProduce
\* 钥的可用性只会因环境故障而失
NoLossFromProtocol == \A s \in Seats : ~crashed[s] => kOk[s]
OneChanging == OneAtATime => Cardinality({s \in Seats : Changing(s)}) <= 1
SuspendedNoVote == \A s \in Seats : susp[s] > 0 => ~CanVote(s)
\* 待确认期间仍由旧钥投票；后继起不来也不丢席
PendingKeepsOld == \A s \in Seats : (pend[s] # "none" /\ ~crashed[s]) => kOk[s]
=============================================================================
