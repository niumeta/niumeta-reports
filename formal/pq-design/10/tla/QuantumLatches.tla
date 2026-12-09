--------------------------- MODULE QuantumLatches ---------------------------
(* 10 的两闩、金丝雀、配对曲线证据与哈希腿。一步 Block 出一块；Tick 是跨小时的块。
   Mut 选变异负控，"none" 为规格本身。 *)
EXTENDS Integers
CONSTANTS MaxT, Sunset, Wait, Off, HasHash, Mut
VARIABLES t,                 \* 活动纪元
          ecc, bls, lat,     \* 普通曲线、配对曲线、格是否真的已破（事实，链上不可见）
          can, pr,           \* 金丝雀在案（曲线 1–3）；配对曲线在案（曲线 4）
          x, a,              \* 两闩的 at
          ev,                \* 证据已入链几块：0、1、2（2 为封顶）
          on, onc,           \* 本块交易、本块证书是否只认哈希腿
          frz,               \* 桥入金是否已锁
          k, dk,             \* 码 1 立案；是否曾生效
          bad                \* 到了该换腿的那一块仍被伪造成功
vars == <<t, ecc, bls, lat, can, pr, x, a, ev, on, onc, frz, k, dk, bad>>
Inf == MaxT + 99
None == [f |-> -1, u |-> Inf]
XSet == x < Inf
ASet == a < Inf
Seen == can \/ pr \/ ASet
Void(r, at) == r.f < at /\ at <= r.u
Eff(r, tt, at) == r.f >= 0 /\ tt >= r.u /\ ~Void(r, at)
Want == CASE Mut = "both"  -> (can \/ pr) /\ ASet       \* 两族都出事才切换
          [] Mut = "onlyA" -> ASet                      \* 金丝雀不切换
          [] Mut = "noPr"  -> can \/ ASet               \* 配对曲线不切换
          [] Mut = "grace" -> Seen /\ ~(ASet /\ t < a + 2)   \* 切换留宽限
          [] OTHER         -> Seen
Init == /\ t = 0 /\ ecc = FALSE /\ bls = FALSE /\ lat = FALSE /\ can = FALSE /\ pr = FALSE
        /\ x = Inf /\ a = Inf /\ ev = 0 /\ on = FALSE /\ onc = FALSE /\ frz = FALSE
        /\ k = None /\ dk = FALSE /\ bad = FALSE
Chain == <<t, ev, on, onc>>
Fact  == <<ecc, bls, lat>>
Keys  == <<k, dk, bad>>
BreakE == ~ecc /\ ecc' = TRUE /\ UNCHANGED <<Chain, bls, lat, can, pr, x, a, frz, Keys>>
BreakB == ~bls /\ bls' = TRUE /\ UNCHANGED <<Chain, ecc, lat, can, pr, x, a, frz, Keys>>
BreakL == ~lat /\ lat' = TRUE /\ UNCHANGED <<Chain, ecc, bls, can, pr, x, a, frz, Keys>>
SetX == x' = (IF XSet /\ Mut # "rewrite" THEN x ELSE t + Off)
Canary == /\ ~can /\ (ecc \/ Mut = "free") /\ can' = TRUE /\ SetX
          /\ frz' = (frz \/ Mut # "nolock") /\ UNCHANGED <<Chain, Fact, pr, a, Keys>>
\* 只有配对曲线的证据：换腿、锁桥；不置 X，不算金丝雀在案
Pairing == /\ ~pr /\ bls /\ pr' = TRUE /\ frz' = TRUE
           /\ (IF Mut = "equal" THEN SetX /\ can' = TRUE ELSE UNCHANGED <<x, can>>)
           /\ UNCHANGED <<Chain, Fact, a, Keys>>
DaoX == ~XSet /\ SetX /\ UNCHANGED <<Chain, Fact, can, pr, a, frz, Keys>>
Alarm == ~ASet /\ a' = t + Off /\ UNCHANGED <<Chain, Fact, can, pr, x, frz, Keys>>   \* 可以是误报
FileK == /\ k.f = -1 /\ ~ASet /\ k' = [f |-> t, u |-> t + 1 + Wait]
         /\ UNCHANGED <<Chain, Fact, can, pr, x, a, frz, dk, bad>>
\* 伪造混合签名须经典与格两腿皆破：账户看普通曲线，证书看任一条经典曲线
Forge == /\ ~bad /\ lat
         /\ \/ ecc /\ ~on /\ bad' = (ev >= 1)
            \/ (ecc \/ bls) /\ ~onc /\ bad' = (ev >= 2)
         /\ UNCHANGED <<Chain, Fact, can, pr, x, a, frz, k, dk>>
\* 证据在块 e：交易自 e + 1、证书自 e + 2 换腿（08.2.3 取两块前的状态）
Step == /\ ev' = (IF Seen THEN (IF ev < 2 THEN ev + 1 ELSE 2) ELSE 0)
        /\ on' = Want /\ onc' = (IF Mut = "slowcert" THEN onc ELSE on)
Block == /\ ev < 2 /\ Seen /\ Step
         /\ UNCHANGED <<t, Fact, can, pr, x, a, frz, Keys>>
DateAt == IF Mut = "late" THEN Sunset + 1 ELSE Sunset
Tick == /\ t < MaxT /\ t' = t + 1 /\ Step
        /\ x' = (IF ~XSet /\ t + 1 >= DateAt THEN t + 1 ELSE x)
        /\ dk' = (dk \/ Eff(k, t + 1, a))
        /\ UNCHANGED <<Fact, can, pr, a, frz, k, bad>>
Next == BreakE \/ BreakB \/ BreakL \/ Canary \/ Pairing \/ DaoX \/ Alarm \/ FileK \/ Forge \/ Block \/ Tick
Spec == Init /\ [][Next]_vars /\ WF_vars(Tick)
-----------------------------------------------------------------------------
Monotone == [][(XSet => x' = x) /\ (ASet => a' = a) /\ (can => can') /\ (pr => pr')
               /\ (on => on') /\ (onc => onc') /\ (frz => frz')]_vars
NoFalseCanary == can => ecc
CanaryMeansX == can => XSet
DateMeansX == t >= Sunset => XSet
NoRetroA == dk => Eff(k, t, a)                 \* 已生效的换钥不倒回
NoLateA == (k.f >= 0 /\ ASet /\ ~dk) => ~Eff(k, MaxT + 50, a)   \* 未生效的永不生效
NoExposure == ~bad                             \* 交易自 e + 1、证书自 e + 2 起伪造不成
NoSwitchByX == (on \/ onc) => Seen             \* 只由日期或 DAO 置的 X 不换腿
Payable == on => HasHash                       \* 换腿那一刻人人付得了款
EvidenceLocks == (can \/ pr) => frz
NeverStops == <>(t = MaxT)                     \* 任何证据次序下链都不停
=============================================================================
