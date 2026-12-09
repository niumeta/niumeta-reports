---------------------------- MODULE KeySetRotation ----------------------------
EXTENDS Integers, FiniteSets
CONSTANTS TSelf, TRec, Margin,  \* 活动纪元
          InitC, InitB,         \* 初始持有者，{"O","A"} 的子集
          InitI, InitG, InitS,  \* 独立位；守护人 "none" / "orig"；初始 min_level = 3
          GO, GA,               \* 原守护人中原主 / 对手可动用的档：0 不足 m，1 够 m，2 够 m2
          InitD, InitR,         \* 设备钥在谁手里（{} 为已丢失、毁坏或自撤销）；是否已有设备记录
          FeeOwner,             \* 仅反例为 TRUE：手续费从 owner 余额扣
          Forge,                \* 对手能伪造 ML-DSA 与 Ed25519
          Latches,              \* 允许发生的证据，{"A","Q"} 的子集：格告警、金丝雀在案；时刻与次序由对手选
          Awake,                \* FALSE：原主整个过程不响应
          DevOnly,              \* TRUE：原主重置设备钥时不同案换签名钥
          ClkMax                \* 时钟封顶值；0 为不计时
VARIABLES C, B, I, g, S,        \* S：当前 policy 的 min_level = 3，只认含哈希签名的方案
          D, R, W, wn,          \* 设备钥持有者；有设备记录；待登记的设备 "none" / "O" / "A"；使 W 生效的那件立案等了几个纪元
          pend, cd,
          aSet, qSet, aNew,     \* 格告警、金丝雀已在案；格告警本纪元内刚置
          clk, phase
kv   == <<C, B, I, g, S>>
dv   == <<D, R, W, wn>>
lv   == <<aSet, qSet, aNew>>
vars == <<kv, dv, pend, cd, lv, clk, phase>>
Cool  == 1 + 2 * TRec + Margin
ShortCool == 1 + TRec + Margin  \* 仅反例配置以它替换 Cool
\* 反对不动冷却，到期作废那一刻才记（02.2.23 的 cooldown）
ObjCool == cd
PreCool == pend.t + TRec + Cool \* 仅反例配置以它替换 ObjCool：反对时预记，告警作废不清
None  == [kind |-> "none"]
Kinds == {"C", "B", "BC", "G"}
Scopes == {"keys", "policy", "backup", "indep", "all", "dev"}   \* dev：只重置设备钥
\* 设备钥规则（02 §2.10），各有一个只供反例配置替换的写法
ResetKinds  == {"B", "BC", "G"}
KResets     == Kinds                    \* 当前钥也可重置
GCannot     == {"B", "BC"}              \* 守护人不可重置
ResetWait   == TRec
ShortReset  == TSelf                    \* 带重置的立案不等满 T_rec
CancelReset == TRUE
OldInPend   == TRUE                     \* 待定期间旧设备钥照常有效
No          == FALSE
IndepNewB   == TRUE                     \* 守护人把独立位由 0 改 1 须同案换后备钥（02.2.17）；仅反例为 FALSE
MayReg(w)   == IF W = "none" THEN ~R ELSE W = w   \* 登记：无记录，或与待登记的摘要相符
AnyReg(w)   == IF W = "none" THEN ~R ELSE TRUE    \* 不核摘要
ReReg(w)    == W \in {"none", w}                  \* 已有记录也可凭当前钥登记
Lvl0(w) == CASE g = "none" -> 0
             [] g = "orig" -> (IF w = "O" THEN GO ELSE GA)
             [] OTHER      -> (IF g = w THEN 2 ELSE 0)
\* 哈希腿（10.2.20）：任一证据在案，一切签名只认 0x0201；人人自登记起就有该钥，所以没有换钥过渡期
H == aSet \/ qSet
Lvl(w) == IF w = "A" /\ Forge /\ g # "none" /\ ~H THEN 2 ELSE Lvl0(w)
HasK(w) == w \in C \/ (w = "A" /\ Forge /\ ~S /\ ~H)
Can(w, k) == CASE k = "C"  -> HasK(w)
               [] k = "B"  -> w \in B /\ ~I
               [] k = "BC" -> w \in B /\ HasK(w)
               [] k = "G"  -> Lvl(w) >= 1 /\ cd = 0
Rank(k) == CASE k = "C" -> 1
             [] k = "G" -> (IF I THEN 2 ELSE 3)
             [] OTHER -> (IF I THEN 3 ELSE 2)
Scope(k) == (CASE k = "C" -> {"keys", "policy"}
               [] k = "G" -> (IF I THEN {"keys"} ELSE {"keys", "backup", "indep"})
               [] OTHER   -> {"keys", "all"}) \cup {"dev"}
Delay(k, sc, dr) == IF dr # "none" THEN ResetWait
                    ELSE IF sc = "keys" /\ k \in {"C", "BC"} THEN TSelf ELSE TRec
\* 置位当纪元内、置位之后的同类立案一律拒（10 §3.2）
Barred(k) == aNew /\ k \in {"C", "G"}
File(w, k, sc, dr) ==
  /\ Can(w, k) /\ sc \in Scope(k) /\ ~Barred(k)
  /\ dr # "none" => k \in ResetKinds
  /\ sc = "dev" => dr # "none"
  /\ pend = None \/ (pend # None /\ Rank(k) > pend.rank)
  /\ pend' = [kind |-> k, by |-> w, rank |-> Rank(k), sc |-> sc, t |-> 1 + Delay(k, sc, dr), st |-> 0, dr |-> dr, n |-> 0]
  /\ cd' = IF pend # None /\ pend.kind = "G" THEN Cool ELSE cd
  /\ UNCHANGED <<kv, dv, lv>>
MayCancel(w, k) == pend # None /\ k # "G" /\ Can(w, k) /\ Rank(k) >= pend.rank /\ (pend.dr # "none" => CancelReset)
Cancel(w, k) ==
  /\ MayCancel(w, k)
  /\ pend' = None
  /\ cd' = IF pend.kind = "G" THEN Cool ELSE cd
  /\ UNCHANGED <<kv, dv, lv>>
Object(w) ==
  /\ pend # None /\ pend.kind \in {"B", "G"} /\ pend.st = 0
  /\ HasK(w) \/ w \in B
  /\ pend' = [pend EXCEPT !.st = 1, !.t = @ + TRec]
  /\ cd' = ObjCool
  /\ UNCHANGED <<kv, dv, lv>>
Confirm(w) ==
  /\ pend # None /\ pend.kind = "G" /\ pend.st = 1 /\ Lvl(w) = 2
  /\ pend' = [pend EXCEPT !.st = 2]
  /\ UNCHANGED <<kv, dv, lv, cd>>
\* 设备钥三个即时动作都由当前钥发起：登记；旧机确认换机；自撤销（记录留着）
CanUse(w) == w \in D /\ (pend = None \/ (pend # None /\ (pend.dr = "none" \/ OldInPend)))
Reg(w) == /\ HasK(w) /\ MayReg(w)
          /\ D' = {w} /\ R' = TRUE /\ W' = "none" /\ wn' = 0
          /\ UNCHANGED <<kv, pend, cd, lv>>
Swap(w) == /\ HasK(w) /\ CanUse(w) /\ D # {w} /\ D' = {w} /\ UNCHANGED <<R, W, wn, kv, pend, cd, lv>>
Drop(w) == /\ HasK(w) /\ CanUse(w) /\ D' = {} /\ UNCHANGED <<R, W, wn, kv, pend, cd, lv>>
SetA == /\ "A" \in Latches /\ ~aSet
        /\ aSet' = TRUE /\ aNew' = TRUE
        /\ pend' = (IF pend # None /\ pend.kind \in {"C", "G"} THEN None ELSE pend)
        /\ UNCHANGED <<kv, dv, cd, qSet>>
SetQ == /\ "Q" \in Latches /\ ~qSet
        /\ qSet' = TRUE
        /\ UNCHANGED <<kv, dv, pend, cd, aSet, aNew>>
Skip == UNCHANGED <<kv, dv, pend, cd, lv>>
Adv == \/ \E k \in Kinds, sc \in Scopes, dr \in {"none", "A"} : File("A", k, sc, dr)
       \/ \E k \in Kinds : Cancel("A", k)
       \/ Object("A") \/ Confirm("A") \/ Reg("A") \/ Swap("A") \/ Drop("A") \/ SetA \/ SetQ \/ Skip
\* 原主的固定应对（02.2.30）
GFull    == "backup"
GFullInd == "indep"                     \* 原主经守护人找回时同案改成独立型
Full(k) == CASE k = "C" -> "policy" [] k = "G" -> (IF I THEN "keys" ELSE GFull) [] OTHER -> "all"
\* 手续费从 owner 余额扣时，持当前钥的窃贼转空余额、并抢先转走补入的钱，原主的 K、B 类动作付不了费
Pay(k)  == ~(FeeOwner /\ HasK("A") /\ k # "G")
OK(k)   == Can("O", k) /\ ~Barred(k) /\ Pay(k)
Wide(k) == IF k \in {"B", "BC"} THEN 1 ELSE 0   \* 同级时取可改字段多的：守护人改不了 min_level 与守护人集合
Best(k) == OK(k) /\ \A j \in Kinds : OK(j) => Rank(j) < Rank(k) \/ (Rank(j) = Rank(k) /\ Wide(j) <= Wide(k))
KeyThreat == \/ "A" \in C \cup B \/ Lvl0("A") >= 1 \/ ~HasK("O") \/ (Forge /\ ~S /\ ~H)
\* 设备钥不在原主手里，或在对手手里，而又没有等着原主去登记的
DevThreat == D # {"O"} /\ W # "O" /\ (R \/ W = "A")
FileBest == \E k \in Kinds : /\ Best(k)
                             /\ LET dr == IF DevThreat /\ k \in ResetKinds THEN "O" ELSE "none"
                                IN File("O", k, IF DevOnly /\ dr = "O" THEN "dev" ELSE Full(k), dr)
OwnerMove ==
  IF ~Awake THEN Skip
  ELSE IF pend # None /\ pend.by = "A"
  THEN IF \E k \in Kinds \ {"G"} : Pay(k) /\ MayCancel("O", k)
       THEN \E k \in Kinds \ {"G"} : Pay(k) /\ Cancel("O", k)
       ELSE IF \E k \in Kinds : OK(k) /\ Rank(k) > pend.rank
       THEN FileBest
       ELSE IF pend.kind \in {"B", "G"} /\ pend.st = 0 /\ (HasK("O") \/ "O" \in B) /\ Pay("B")
       THEN Object("O") ELSE Skip
  ELSE IF HasK("O") /\ MayReg("O") /\ Pay("C") THEN Reg("O")
  ELSE IF pend # None
  THEN IF pend.kind = "G" /\ pend.st = 1 /\ Lvl("O") = 2 THEN Confirm("O")
       ELSE Skip
  ELSE IF \/ KeyThreat /\ \E k \in Kinds : OK(k)
          \/ DevThreat /\ \E k \in ResetKinds : OK(k)
       THEN FileBest
       ELSE Skip
Dec(n) == IF n > 0 THEN n - 1 ELSE 0
Tick ==
  /\ aNew' = FALSE /\ UNCHANGED <<aSet, qSet>>
  /\ clk' = (IF clk < ClkMax THEN clk + 1 ELSE clk)
  /\ IF pend = None THEN cd' = Dec(cd) /\ UNCHANGED <<kv, dv, pend>>
     ELSE IF pend.t > 1 THEN pend' = [pend EXCEPT !.t = @ - 1, !.n = @ + 1] /\ cd' = Dec(cd) /\ UNCHANGED <<kv, dv>>
     ELSE IF pend.kind = "G" /\ pend.st = 1 THEN pend' = None /\ cd' = Cool /\ UNCHANGED <<kv, dv>>
     ELSE /\ C' = (IF pend.sc = "dev" THEN C ELSE {pend.by})
          /\ S' = (IF pend.sc \in {"policy", "all"} THEN pend.by = "O" /\ Forge ELSE S)
          /\ B' = (IF pend.sc \in {"backup", "all"} \/ (pend.sc = "indep" /\ IndepNewB) THEN {pend.by} ELSE B)
          /\ I' = (IF pend.sc = "indep" THEN TRUE ELSE I)
          \* 能伪造格签名的对手可冒充任何未换哈希签名的守护人：默认型原主此时须去掉守护人
          /\ g' = (IF pend.sc \in {"policy", "all"}
                   THEN (IF pend.by = "O" /\ Forge /\ ~I THEN "none" ELSE pend.by) ELSE g)
          /\ IF pend.dr = "none" THEN UNCHANGED dv
             ELSE D' = {} /\ W' = pend.dr /\ wn' = pend.n + 1 /\ UNCHANGED R
          /\ pend' = None
          /\ cd' = (IF pend.kind = "G" THEN 0 ELSE Dec(cd))
Init == /\ C = InitC /\ B = InitB /\ I = InitI /\ g = InitG /\ S = InitS
        /\ D = InitD /\ R = InitR /\ W = "none" /\ wn = 0
        /\ pend = None /\ cd = 0 /\ phase = 0 /\ clk = 0
        /\ aSet = FALSE /\ qSet = FALSE /\ aNew = FALSE
\* 每纪元：对手至多两步 → 原主两步 → 对手至多两步 → 走时
Next == \/ phase \in {0, 1, 4, 5} /\ Adv /\ phase' = phase + 1 /\ UNCHANGED clk
        \/ phase \in {2, 3} /\ OwnerMove /\ phase' = phase + 1 /\ UNCHANGED clk
        \/ phase = 6 /\ Tick /\ phase' = 0
Spec == Init /\ [][Next]_vars /\ WF_vars(Next)
-----------------------------------------------------------------------------
TypeOK == /\ C \subseteq {"O","A"} /\ B \subseteq {"O","A"} /\ I \in BOOLEAN /\ cd \in 0..Cool
          /\ D \subseteq {"O","A"} /\ W \in {"none","O","A"} /\ (W # "none" => D = {})
NoGuardianNoG == (pend # None /\ pend.kind = "G") => g # "none"
IndepGuarded  == I => g # "none"                        \* 独立型必有守护人
NewFiling     == pend' # None /\ pend'.st = 0 /\ (pend = None \/ pend'.rank > pend.rank)
NoFreeFiling  == [][NewFiling /\ phase # 6 => Can(pend'.by, pend'.kind)]_vars
BackupByB     == [][B' # B => pend.kind # "C"]_vars     \* 只持当前钥改不了后备钥
IndepByG      == [][(~I /\ I') => pend.kind = "G"]_vars
\* 闩之后，凭已失效签名立的案不得生效
NoStaleA == (aSet /\ pend # None /\ pend.kind \in {"C", "G"}) => ~aNew
\* 设备钥换到没有它的人手里：要么从无记录，要么那件立案等满了 1 + T_rec
DevWaited == [][\A w \in {"O","A"} : (w \notin D /\ w \in D') => ~R \/ (W = w /\ wn >= 1 + TRec)]_vars
DevLate   == "A" \in D => clk >= ClkMax                 \* 对手最早何时拿到设备钥
NeverDev  == "A" \notin D                               \* 对手始终拿不到设备钥
KeepDev   == CanUse("O")                                \* 原主的设备钥始终可用
Expelled == /\ HasK("O") /\ "A" \notin C \cup B /\ ~HasK("A") /\ Lvl0("A") = 0 /\ pend = None
            /\ D = {"O"} /\ W = "none"
Recovers    == <>Expelled
DevBack     == <>(D = {"O"} /\ HasK("O"))               \* 原主拿回设备钥（不要求逐出持当前钥者）
Control     == HasK("O")
NeverLocked == []<>Control
=============================================================================
