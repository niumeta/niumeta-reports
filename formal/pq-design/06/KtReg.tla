------------------------------- MODULE KtReg -------------------------------
(* 06 §2.7（06.2.21）：登记一侧。目标：只防大规模重复——一证一号是精确判定，
   同一分桶内同一张脸至多 Cap 个登记；一人凭几本证件有几个登记是允许的。
   只建标签表、账户记录、版本与窗口、取消标记与“登记是否有效”的判定；证件核验、人脸比对
   按结果建（Honest = 核验不被骗过；ImpostorOn = 证件核验可被骗过）。

   证件 = <<持证人, 序号>>；序号 1 的证件由 X 国签发，其余由别国签发。一个人的全部证件
   落在同一个分桶里（对桶内上限最不利的情形；跨桶不计数，不建）。
   登记 = 账户：标签指向账户，账户记录只存最近一次写入的标签（last）与人脸模板归属（face）。

   版本 st：none / cur 现行 / prot 受保护 / dep 已弃用（vw = 所属窗口）。
   窗口 wst：none / open / closed。SingleWin = TRUE 时任一时刻至多一个未闭窗口：
   窗口未闭又弃用的，沿用同一窗口（期限随最后一次弃用重算，这里“闭合”是任意时刻可发生的环境步）。

   标签起效 InForce := 等待已满（hold = 0 或该窗口已闭）/\ 版本未过期（受保护，或已弃用而其窗口未闭）
                       /\ 未被取消标记命中。
   取消标记有两类对象，共用一个判定函数 Hit："iss" = X 国签发的证件；"ver" = 由 2 号核验机构核验的标签（by = 写入时的核验者）。
   BadVer = TRUE 时 2 号核验机构作假：证件、人脸、桶内上限、较旧版本的占用都不核，只受块内判得出的几项约束。
   登记有效 Valid(a) := 账户记录所指的标签仍属本账户且起效。 *)
EXTENDS Naturals, FiniteSets
CONSTANTS Persons, Accts, None, NDocs, Cap, MaxVer, MaxRot, MaxDep, MaxClk,
          Scope,       \* "prot" 证件标签与桶内人脸查全部受保护版本；"cur" 负控：只查现行版本
          HoldOn,      \* 窗口内写入而账户当时无效的，等到窗口闭合才起效；负控 FALSE
          HoldLapsed,  \* 上一条对“曾经有效、现已无效”的账户同样适用；负控 FALSE = 只对全新账户
          SingleWin,   \* 任一时刻至多一个未闭窗口；负控 FALSE = 每次弃用各开一个
          CapOn,       \* 桶内同脸达到 Cap 即拒；负控 FALSE
          FaceCheck,   \* 账户已有模板时，写入须与模板一对一相符；负控 FALSE
          SeatFollow,  \* 席位资格读登记是否有效；负控 FALSE
          Marks,       \* 建哪几类取消标记，{"iss", "ver"} 的子集（只为控制状态数）
          Vers,        \* 核验机构，{1} 或 {1, 2}
          BadVer,      \* 2 号核验机构作假
          VerRead,     \* 判“起效”时读核验机构的标记；负控 FALSE
          OccCancelled,\* 负控 TRUE：被取消的标签仍算占用
          ClaimOn,     \* 是否建按期领取（只为控制状态数）
          SnapshotOn,  \* 按期计的权利取期初有效；负控 FALSE
          ImpostorOn   \* 对手：证件核验被骗过，可用别人的证件
VARIABLES st, vw, cur, wst, tag, hold, born, last, face, usr, seat, clk, mk, nr, nd, elig, claimed, by
vars == <<st, vw, cur, wst, tag, hold, born, last, face, usr, seat, clk, mk, nr, nd, elig, claimed, by>>
ver  == <<st, vw, cur, wst, nr, nd>>
reg  == <<tag, hold, born, last, face, usr, by>>
stp  == <<clk, mk>>
clm  == <<elig, claimed>>

Docs == Persons \X (1..NDocs)
IsX(d) == d[2] = 1
V == 1..MaxVer
Wins == 1..MaxDep
Prot == {v \in V : st[v] \in {"cur", "prot"}}
ScopeV == IF Scope = "cur" THEN {cur} ELSE Prot
OpenWins == {k \in Wins : wst[k] = "open"}
AnyOpen == OpenWins # {}
TopOpen == CHOOSE k \in OpenWins : \A j \in OpenWins : j <= k

VerLive(v) == IF st[v] = "dep" THEN wst[vw[v]] = "open" ELSE st[v] \in {"cur", "prot"}
HoldDone(v, d) == IF hold[v][d] = 0 THEN TRUE ELSE wst[hold[v][d]] = "closed"
Covers(o, v, d) == IF o = "iss" THEN IsX(d) ELSE by[v][d] = 2
Hit(o, v, d) == /\ Covers(o, v, d) /\ mk[o].s # "none" /\ born[v][d] >= mk[o].f
                /\ (mk[o].s = "open" \/ born[v][d] < mk[o].u)
Cancelled(v, d) == tag[v][d] # None /\ \E o \in Marks : (o = "ver" => VerRead) /\ Hit(o, v, d)
Open(o) == o \in Marks /\ mk[o].s = "open"
Occupied(v, d, a) == tag[v][d] \notin {None, a} /\ (OccCancelled \/ ~Cancelled(v, d))
InForce(v, d) == tag[v][d] # None /\ HoldDone(v, d) /\ VerLive(v) /\ ~Cancelled(v, d)
Valid(a) == /\ last[a] # None
            /\ LET v == last[a][1] d == last[a][2] IN tag[v][d] = a /\ InForce(v, d)

Init == /\ st = [v \in V |-> IF v = 1 THEN "cur" ELSE "none"] /\ vw = [v \in V |-> 0] /\ cur = 1
        /\ wst = [k \in Wins |-> "none"] /\ nr = 0 /\ nd = 0
        /\ tag = [v \in V |-> [d \in Docs |-> None]] /\ hold = [v \in V |-> [d \in Docs |-> 0]]
        /\ born = [v \in V |-> [d \in Docs |-> 0]]
        /\ last = [a \in Accts |-> None] /\ face = [a \in Accts |-> None] /\ usr = [a \in Accts |-> None]
        /\ seat = [a \in Accts |-> FALSE]
        /\ by = [v \in V |-> [d \in Docs |-> 0]]
        /\ clk = 0 /\ mk = [o \in Marks |-> [s |-> "none", f |-> 0, u |-> 0]] /\ elig = {} /\ claimed = {}

(* 换版：旧版本继续受保护 *)
Rotate == /\ cur < MaxVer /\ nr < MaxRot /\ nr' = nr + 1 /\ cur' = cur + 1
          /\ st' = [st EXCEPT ![cur] = "prot", ![cur + 1] = "cur"]
          /\ UNCHANGED <<vw, wst, nd, reg, seat, stp, clm>>
(* 弃用：全部受保护版本改为已弃用并归入窗口；新版本成为现行 *)
Deprecate ==
    /\ cur < MaxVer /\ nd < MaxDep /\ nd' = nd + 1 /\ cur' = cur + 1
    /\ LET k == IF SingleWin /\ AnyOpen THEN TopOpen ELSE nd + 1 IN
       /\ st' = [v \in V |-> IF v \in Prot THEN "dep" ELSE IF v = cur + 1 THEN "cur" ELSE st[v]]
       /\ vw' = [v \in V |-> IF v \in Prot THEN k ELSE vw[v]]
       /\ wst' = [wst EXCEPT ![k] = "open"]
    /\ UNCHANGED <<nr, reg, seat, stp, clm>>
(* 窗口闭合（期限届满）；多个未闭窗口时按先后闭合 *)
Close(k) == /\ wst[k] = "open" /\ \A j \in OpenWins : k <= j
            /\ wst' = [wst EXCEPT ![k] = "closed"]
            /\ UNCHANGED <<st, vw, cur, nr, nd, reg, seat, stp, clm>>

(* 写标签：首次登记与续登是同一个动作 *)
Bucket(p, a, S) == Cardinality({b \in Accts \ {a} : face[b] = p /\ \E v \in S, x \in Docs : tag[v][x] = b})
Write(p, a, d, q) ==
    LET bad == BadVer /\ q = 2 S == IF bad THEN {cur} ELSE ScopeV IN
    /\ bad \/ face[a] = None \/ face[a] = p \/ ~FaceCheck
    /\ bad \/ d[1] = p \/ ImpostorOn
    /\ ~(Open("iss") /\ IsX(d)) /\ ~(Open("ver") /\ q = 2)
    /\ \A v \in S : ~Occupied(v, d, a)
    /\ ~(last[a] = <<cur, d>> /\ tag[cur][d] = a /\ ~Cancelled(cur, d))
    /\ CapOn /\ ~bad => Bucket(p, a, ScopeV) < Cap
    /\ tag' = [tag EXCEPT ![cur][d] = a]
    /\ hold' = [hold EXCEPT ![cur][d] =
                  IF HoldOn /\ AnyOpen /\ ~(IF HoldLapsed THEN Valid(a) ELSE last[a] # None) THEN TopOpen ELSE 0]
    /\ born' = [born EXCEPT ![cur][d] = clk] /\ by' = [by EXCEPT ![cur][d] = q]
    /\ last' = [last EXCEPT ![a] = <<cur, d>>]
    /\ face' = [face EXCEPT ![a] = IF @ = None THEN p ELSE @]
    /\ usr' = [usr EXCEPT ![a] = p]
    /\ UNCHANGED <<ver, seat, stp, clm>>

Take(a) == /\ Valid(a) /\ ~seat[a] /\ seat' = [seat EXCEPT ![a] = TRUE] /\ UNCHANGED <<ver, reg, stp, clm>>

(* 按期计的权利（分发）：键是账户；资格取期初有效的登记 *)
NewPeriod == /\ ClaimOn /\ (claimed # {} \/ elig # {a \in Accts : Valid(a)})
             /\ elig' = {a \in Accts : Valid(a)} /\ claimed' = {}
             /\ UNCHANGED <<ver, reg, seat, stp>>
Claim(a) == /\ ClaimOn /\ Valid(a) /\ a \notin claimed /\ (SnapshotOn => a \in elig)
            /\ claimed' = claimed \cup {a} /\ UNCHANGED <<ver, reg, seat, stp, elig>>

(* 取消标记：取消对象 o 自 f 起的登记；重新放开只对其后写入的标签有效。两类对象同一动作 *)
Tick == /\ Marks # {} /\ clk < MaxClk /\ clk' = clk + 1 /\ UNCHANGED <<ver, reg, seat, mk, clm>>
Stop(o, f) == /\ mk[o].s = "none" /\ f <= clk /\ mk' = [mk EXCEPT ![o] = [s |-> "open", f |-> f, u |-> 0]]
              /\ UNCHANGED <<ver, reg, seat, clk, clm>>
Reopen(o) == /\ mk[o].s = "open" /\ clk > mk[o].f /\ mk' = [mk EXCEPT ![o].s = "closed", ![o].u = clk]
             /\ UNCHANGED <<ver, reg, seat, clk, clm>>

Next == \/ Rotate \/ Deprecate \/ Tick \/ NewPeriod
        \/ \E k \in Wins : Close(k)
        \/ \E o \in Marks : Reopen(o) \/ \E f \in 0..MaxClk : Stop(o, f)
        \/ \E a \in Accts : Take(a) \/ Claim(a)
        \/ \E p \in Persons, a \in Accts, d \in Docs, q \in Vers : Write(p, a, d, q)
Spec == Init /\ [][Next]_vars
-----------------------------------------------------------------------------
Honest == ~ImpostorOn /\ ~BadVer
ValidOf(p) == {a \in Accts : Valid(a) /\ usr[a] = p}
EffSeat(a) == seat[a] /\ (SeatFollow => Valid(a))
Min(x, y) == IF x < y THEN x ELSE y

(* R1 弃用、换版都不使登记多出来：一人的有效登记数不超过他用过的证件数。
      “同一本证件任一时刻只支撑一个有效登记”在窗口内不成立，也不需要：持两本证件的人可在续登时
      把两本证件对调到两个账户上，旧标签算不出来，查不到，但有效登记仍是两个。 *)
DocBound == Honest => \A p \in Persons : Cardinality(ValidOf(p)) <= NDocs
(* R2 桶内上限：同一分桶内同一张脸的有效登记不超过 Cap（比对按理想情形建） *)
FaceCapOK == Honest => \A p \in Persons : Cardinality(ValidOf(p)) <= Cap
(* R3 席位不超过有效登记数：登记失效的席位不再计入在任 *)
SeatBound == Honest => \A p \in Persons :
                Cardinality({a \in Accts : EffSeat(a) /\ usr[a] = p}) <= Min(Cap, NDocs)
(* R4 照做的用户没有空档：持现行版本下起效标签的登记，只在换版、弃用或取消标记变动时才可能失效 *)
NoGap == [][\A a \in Accts : (Valid(a) /\ last[a][1] = cur /\ cur' = cur /\ mk' = mk /\ last'[a] = last[a])
                => Valid(a)']_vars
(* R5 标记不波及对象之外：某一对象的标记变动，不改变“最近一次标签不属于它”的登记是否有效 *)
StopExact == [][\A o \in Marks : mk'[o] # mk[o] =>
                   \A a \in Accts : (last[a] # None /\ ~Covers(o, last[a][1], last[a][2])) => (Valid(a)' = Valid(a))]_vars
(* R6 标记在位时，范围内的标签都不起效 *)
StopSound == \A v \in V, d \in Docs, o \in Marks : (tag[v][d] # None /\ Hit(o, v, d)) => ~InForce(v, d)
(* R8 被取消的标签不占死证件：持证人本人，只要别的判据都满足，而占着这本证件的别人的标签都已被取消，就一定写得进去 *)
RecoverOK == \A d \in Docs, a \in Accts, q \in Vers :
                LET p == d[1] IN
                (/\ ~(BadVer /\ q = 2) /\ face[a] \in {None, p} /\ ~(Open("iss") /\ IsX(d)) /\ ~(Open("ver") /\ q = 2)
                 /\ Bucket(p, a, ScopeV) < Cap /\ last[a] # <<cur, d>>
                 /\ \A v \in ScopeV : tag[v][d] \in {None, a} \/ Cancelled(v, d)) => ENABLED Write(p, a, d, q)
(* R9 取消作假的核验机构（起始时刻取 0）之后，窗口之外，R1、R2 的界恢复 *)
Cleared == "ver" \in Marks /\ mk["ver"].s = "open" /\ mk["ver"].f = 0
VerCleared == Cleared /\ ~AnyOpen => \A p \in Persons : Cardinality(ValidOf(p)) <= Min(Cap, NDocs)

(* R7 一期之内，一人领取的次数不超过他用过的证件数（窗口闭合的那一期也是） *)
ClaimBound == Honest => \A p \in Persons : Cardinality({a \in claimed : usr[a] = p}) <= NDocs

(* 可达性见证（应被违反） *)
W_Two     == \A p \in Persons : Cardinality(ValidOf(p)) <= 1            \* 两本证件 ⇒ 两个有效登记：允许
W_Carry   == \A a \in Accts : ~(Valid(a) /\ nd > 0 /\ ~AnyOpen /\ seat[a])  \* 续登后窗口闭合，席位照旧
W_Revive  == \A a \in Accts : ~(Valid(a) /\ mk["iss"].s = "closed" /\ IsX(last[a][2]))  \* 重新放开后重登即恢复
W_Squat   == \A d \in Docs, a \in Accts : ~(tag[cur][d] = a /\ usr[a] # d[1] /\ AnyOpen)  \* 窗口内被人抢先占用（须骗过核验）
W_Retake  == ~\E a, b \in Accts, v \in V, d \in Docs : a # b /\ last[b] = <<v, d>> /\ usr[b] # d[1] /\ Cleared /\ Valid(a) /\ usr[a] = d[1] /\ last[a] = <<v, d>>  \* 证件被作假者占过，取消后本人仍写得进去
W_Window  == Cleared => \A p \in Persons : Cardinality(ValidOf(p)) <= Min(Cap, NDocs)  \* 窗口之内 R9 不成立：假登记有效时已换成真核验的，与旧登记并存到闭合
=============================================================================
