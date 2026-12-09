---------------------------- MODULE KtCustody ----------------------------
(* 06 查重密钥：名册、保管与重启、换人、暴露计数、版本、停滞与弃用、弃用后重建（全结构、缩小规模）。
   对应 06 §2.2–§2.6 与 §6.1。不建密码运算：“应答对不对”在模型里是真值，链上不判谁错。
   生产 N = 12、h = 6、T = 7、q = 4；本模型 N = 5、h = 3、T = 3、q = 2（活性配置另用 4 槽）。

   换人只有一条路：T 名在任者对同一（槽位，新成员）附议；没有现行版本时宪法类决议也可以（DaoListOn）。
   链上不记谁在岗，不设自动出列；任何时候没有种子上链。
   链上可见：roster cand creq tenure cur live dep stall exposed。
   链上不可见：node seal bak byz gone knows。 *)
EXTENDS Naturals, FiniteSets, TLC

CONSTANTS
    Slots, Founders, Pool, None, HoldSize, AdoptNeed, ClaimQ, RotateAt, MaxVer,
    MaxByz, MaxByzPool,                 \* 创世名册内 / 其余人选内的恶意身份上限
    MaxLoss, MaxGone, MaxCrash, MaxVote, MaxReg,
    \* —— 负控开关（生产规则：全 TRUE，StallRule = "zero"）——
    TenureCheck,     \* 终身占位（06.2.3）
    DeliverCheck,    \* 只向已提交取钥请求的候任下发（06.2.13）
    BackupOn,        \* 离线备份（06.2.5）
    SealOn,          \* 本机封存件，供无人值守重启（06.2.5）
    HumanOn,         \* 有人到场用离线备份恢复；FALSE = 只看无人值守能走多远
    CapOn,           \* 有现行版本时，空缺槽位不超过 h - q（06.2.14）
    VoteOn,          \* 换人须 T 名在任者附议（06.2.14）；FALSE = 任何人可自行入列
    StrictAdopt,     \* 有不同值即不采用（06.2.8）
    ExposeOn,        \* 在任者被换下时记暴露（06.2.17）
    DaoListOn,       \* 没有现行版本时宪法类决议可换人（06.2.19）；FALSE = 只能靠在任者附议
    ReplaceOn,       \* 在任者可附议换人；负控 FALSE = 谁缺席都换不掉
    VoteNeededOnly,  \* 活性配置用：在任者只对确需换下的槽位附议（只为有界）
    StallRule,       \* "zero" = 连续满期限没有一笔登记写入；"b" = 只在有人来试时才看得见
    FlowOn,          \* 是否有用户来试登记（流量）
    StallOracle      \* "any" 查安全；"dead" 把“连续满 30 天”抽象为“确已毁钥”，查活性

ASSUME 2 * AdoptNeed > HoldSize
Ops     == Founders \cup Pool
N       == Cardinality(Slots)
T       == N - HoldSize + 1
SubKeys == {a \in SUBSET Slots : Cardinality(a) = HoldSize}
Vers    == 1..MaxVer
Range(f) == {f[x] : x \in DOMAIN f}

VARIABLES roster, cand, creq, tenure, cur, live, dep, stall, exposed,
          node, seal, bak, byz, gone, knows, bad, badSeen,
          regs, nLoss, nGone, nCrash, nVote
chainV == <<roster, cand, creq, tenure, cur, live, dep, stall, exposed>>
realV  == <<node, seal, bak, byz, gone, knows>>
ghostV == <<bad, badSeen>>
cntV   == <<regs, nLoss, nGone, nCrash, nVote>>
vars   == <<chainV, realV, ghostV, cntV>>

InitRoster == CHOOSE f \in [Slots -> Founders] : \A x, y \in Slots : x # y => f[x] # f[y]
Keyed      == cur > 0 /\ ~dep                                   \* 有现行版本
Honest(s)  == roster[s] # None /\ roster[s] \notin byz
Present(s) == roster[s] # None /\ roster[s] \notin gone          \* 在任且人还在
CopySlot(s) == Honest(s) /\ Present(s) /\ (node[s] = "key" \/ s \in seal \/ roster[s] \in bak)
Fetched(s) == cand[s] # None /\ creq[s] = 2 /\ cand[s] \notin byz               \* 已取到种子、尚未就位的候任也是一份副本
Dead       == Keyed /\ \E a \in SubKeys : \A s \in a : ~CopySlot(s) /\ ~Fetched(s)
CanReg     == \A a \in SubKeys : Cardinality({s \in a : Honest(s) /\ node[s] = "key"}) >= AdoptNeed
ByzBlock   == \E s \in Slots : roster[s] # None /\ roster[s] \in byz     \* 恶意在任者可让每一笔登记都落不了
RotateDue  == Keyed /\ Cardinality(exposed[cur]) >= RotateAt
SlotVers(s) == {<<s, v>> : v \in live}
Mark(S)    == [v \in Vers |-> IF v \in live THEN exposed[v] \cup S ELSE exposed[v]]
Vacant     == {s \in Slots : roster[s] = None}

Init ==
    /\ roster = InitRoster /\ cand = [s \in Slots |-> None] /\ creq = [s \in Slots |-> 0]
    /\ tenure = [o \in Ops |-> IF \E s \in Slots : InitRoster[s] = o
                               THEN CHOOSE s \in Slots : InitRoster[s] = o ELSE None]
    /\ cur = 0 /\ live = {} /\ dep = FALSE /\ stall = FALSE
    /\ exposed = [v \in Vers |-> {}]
    /\ node = [s \in Slots |-> "nokey"] /\ seal = {} /\ bak = {} /\ gone = {}
    /\ byz \in {B \in SUBSET Ops : Cardinality(B \cap Range(InitRoster)) <= MaxByz
                                    /\ Cardinality(B \ Range(InitRoster)) <= MaxByzPool}
    /\ knows = [o \in Ops |-> {}] /\ bad = FALSE /\ badSeen = FALSE
    /\ regs = 0 /\ nLoss = 0 /\ nGone = 0 /\ nCrash = 0 /\ nVote = 0

SlotOf(o) == CHOOSE s \in Slots : roster[s] = o

Gen ==      \* 创世 / 弃用后重建 / 暴露到线后换版；12 槽都须到场
    /\ cur < MaxVer
    /\ \A s \in Slots : Present(s) /\ node[s] # "down"
    /\ cur = 0 \/ dep \/ (RotateDue /\ \A s \in Slots : node[s] = "key")
    /\ cur' = cur + 1 /\ live' = (IF cur = 0 \/ dep THEN {cur + 1} ELSE live \cup {cur + 1})
    /\ dep' = FALSE /\ stall' = FALSE
    /\ node' = [s \in Slots |-> "key"] /\ seal' = (IF SealOn THEN Slots ELSE {})
    /\ knows' = [o \in Ops |-> IF o \in Range(roster) THEN knows[o] \cup {<<SlotOf(o), cur + 1>>} ELSE knows[o]]
    /\ bak' = (IF ~BackupOn THEN {} ELSE IF cur = 0 \/ dep THEN Range(roster) ELSE bak \cup Range(roster))
    /\ UNCHANGED <<roster, cand, creq, tenure, exposed, byz, gone, ghostV, cntV>>

Crash(s) == /\ node[s] # "down" /\ nCrash < MaxCrash
            /\ node' = [node EXCEPT ![s] = "down"] /\ nCrash' = nCrash + 1
            /\ UNCHANGED <<chainV, seal, bak, byz, gone, knows, ghostV, regs, nLoss, nGone, nVote>>
PowerLossAll == /\ nCrash < MaxCrash /\ node' = [s \in Slots |-> "down"] /\ nCrash' = nCrash + 1
                /\ UNCHANGED <<chainV, seal, bak, byz, gone, knows, ghostV, regs, nLoss, nGone, nVote>>
Start(s) == \* 无人值守：有本机封存件即自行载入
    /\ node[s] = "down" /\ Present(s)
    /\ node' = [node EXCEPT ![s] = IF s \in seal /\ Keyed THEN "key" ELSE "nokey"]
    /\ UNCHANGED <<chainV, seal, bak, byz, gone, knows, ghostV, cntV>>
Restore(s) == \* 有人到场，用离线备份载入并重做封存件
    /\ HumanOn /\ node[s] = "nokey" /\ Present(s) /\ roster[s] \in bak /\ Keyed
    /\ node' = [node EXCEPT ![s] = "key"] /\ seal' = (IF SealOn THEN seal \cup {s} ELSE seal)
    /\ UNCHANGED <<chainV, bak, byz, gone, knows, ghostV, cntV>>
Rebackup(s) == /\ HumanOn /\ BackupOn /\ node[s] = "key" /\ Present(s) /\ roster[s] \notin bak
               /\ bak' = bak \cup {roster[s]}
               /\ UNCHANGED <<chainV, node, seal, byz, gone, knows, ghostV, cntV>>
LoseBackup(o) == /\ o \in bak /\ nLoss < MaxLoss /\ bak' = bak \ {o} /\ nLoss' = nLoss + 1
                 /\ UNCHANGED <<chainV, node, seal, byz, gone, knows, ghostV, regs, nGone, nCrash, nVote>>
LoseSeal(s) == /\ s \in seal /\ nLoss < MaxLoss /\ seal' = seal \ {s} /\ nLoss' = nLoss + 1
               /\ UNCHANGED <<chainV, node, bak, byz, gone, knows, ghostV, regs, nGone, nCrash, nVote>>
GoGone(s) == \* 运营者去世、永久失联：机器停、备份无人能取
    /\ roster[s] # None /\ roster[s] \notin gone /\ roster[s] \notin byz /\ nGone < MaxGone
    /\ gone' = gone \cup {roster[s]} /\ node' = [node EXCEPT ![s] = "down"] /\ nGone' = nGone + 1
    /\ UNCHANGED <<chainV, seal, bak, byz, knows, ghostV, regs, nLoss, nCrash, nVote>>

Eligible(o, s) == /\ o \notin gone /\ o \notin Range(cand)
                  /\ o \notin Range(roster) \/ roster[s] = o          \* 失尽副本者可由附议回到原槽
                  /\ TenureCheck => tenure[o] \in {None, s}
(* 确需换下：人不在了；或在任而一份副本都没有 *)
Needed(s) == /\ roster[s] # None
             /\ roster[s] \in gone \/ (Keyed /\ node[s] = "nokey" /\ s \notin seal /\ roster[s] \notin bak)
VacateTo(s, o) ==
    /\ roster' = [roster EXCEPT ![s] = None] /\ cand' = [cand EXCEPT ![s] = o] /\ creq' = [creq EXCEPT ![s] = 0]
    /\ exposed' = (IF ExposeOn /\ Keyed /\ roster[s] # None THEN Mark({s}) ELSE exposed)
    /\ node' = [node EXCEPT ![s] = "nokey"] /\ seal' = seal \ {s}
(* 换人附议：T 名在任者；诚实者不附议对手，恶意者谁都附议 *)
Replace(s, o) ==
    /\ ReplaceOn /\ Eligible(o, s) /\ (VoteNeededOnly => Needed(s))
    /\ VoteNeededOnly \/ nVote < MaxVote
    /\ VoteOn => Cardinality({x \in Slots \ {s} : Present(x) /\ (Honest(x) => o \notin byz)}) >= T
    /\ (CapOn /\ Keyed) => Cardinality(Vacant \cup {s}) <= HoldSize - AdoptNeed
    /\ VacateTo(s, o) /\ nVote' = (IF VoteNeededOnly THEN nVote ELSE nVote + 1)
    /\ UNCHANGED <<tenure, cur, live, dep, stall, bak, byz, gone, knows, ghostV, regs, nLoss, nGone, nCrash>>
(* 没有现行版本时，宪法类决议换人（弃用决议须随附；模型假设决议不选对手） *)
DaoReplace(s, o) ==
    /\ DaoListOn /\ ~Keyed /\ Eligible(o, s) /\ o \notin byz /\ roster[s] # o
    /\ IF VoteNeededOnly THEN Needed(s) ELSE roster[s] = None \/ roster[s] \in gone \/ roster[s] \in byz
    /\ VacateTo(s, o)
    /\ UNCHANGED <<tenure, cur, live, dep, stall, bak, byz, gone, knows, ghostV, cntV>>
(* 候任：取钥请求（写终身占位）→ 持有者下发 → 就位 *)
KeyReq(s) ==
    /\ cand[s] # None /\ creq[s] = 0 /\ (TenureCheck => tenure[cand[s]] \in {None, s})
    /\ creq' = [creq EXCEPT ![s] = 1] /\ tenure' = [tenure EXCEPT ![cand[s]] = s]
    /\ UNCHANGED <<roster, cand, cur, live, dep, stall, exposed, realV, ghostV, cntV>>
CanDeliver(s) == \A a \in SubKeys : s \in a => \E x \in a \ {s} : roster[x] # None /\ node[x] = "key"
Fetch(s) ==
    /\ Keyed /\ cand[s] # None /\ creq[s] = 1 /\ CanDeliver(s)
    /\ creq' = [creq EXCEPT ![s] = 2] /\ knows' = [knows EXCEPT ![cand[s]] = @ \cup SlotVers(s)]
    /\ bak' = (IF BackupOn THEN bak \cup {cand[s]} ELSE bak)
    /\ UNCHANGED <<roster, cand, tenure, cur, live, dep, stall, exposed, node, seal, byz, gone, ghostV, cntV>>
Ready(s) ==
    /\ cand[s] # None /\ roster[s] = None /\ creq[s] >= (IF Keyed THEN 2 ELSE 1)
    /\ roster' = [roster EXCEPT ![s] = cand[s]] /\ cand' = [cand EXCEPT ![s] = None] /\ creq' = [creq EXCEPT ![s] = 0]
    /\ node' = [node EXCEPT ![s] = IF Keyed THEN "key" ELSE "nokey"]
    /\ seal' = (IF SealOn /\ Keyed THEN seal \cup {s} ELSE seal)
    /\ UNCHANGED <<tenure, cur, live, dep, stall, exposed, bak, byz, gone, knows, ghostV, cntV>>
RogueFetch(o, s) == \* 负控：不核对请求者
    /\ ~DeliverCheck /\ Keyed /\ roster[s] # o /\ ~(SlotVers(s) \subseteq knows[o])
    /\ \A a \in SubKeys : s \in a => \E x \in a : Honest(x) /\ node[x] = "key"
    /\ knows' = [knows EXCEPT ![o] = @ \cup SlotVers(s)]
    /\ UNCHANGED <<chainV, node, seal, bak, byz, gone, ghostV, cntV>>
ByzShare == /\ byz # {}
            /\ LET all == UNION {knows[o] : o \in byz} IN
               /\ \E o \in byz : knows[o] # all
               /\ knows' = [o \in Ops |-> IF o \in byz THEN all ELSE knows[o]]
            /\ UNCHANGED <<chainV, node, seal, bak, byz, gone, ghostV, cntV>>

Register == \* 一笔登记落成：每把子钥都有采用值。有不同值即不采用，本笔不落、状态不变
    /\ Keyed /\ regs < MaxReg
    /\ \E strat \in {"good", "wrong", "sneaky", "silent"} :
        LET HonResp    == {s \in Slots : Honest(s) /\ node[s] = "key"}
            ByzH(a)    == {s \in a : roster[s] # None /\ roster[s] \in byz}
            wrongSet(a) == CASE strat = "wrong"  -> ByzH(a)
                             [] strat = "sneaky" -> IF a \cap HonResp = {} THEN ByzH(a) ELSE {}
                             [] OTHER            -> {}
            goodSet(a) == (a \cap HonResp) \cup
                          (IF strat = "good" \/ (strat = "sneaky" /\ a \cap HonResp # {})
                           THEN {s \in ByzH(a) : node[s] = "key"} ELSE {})
            adoptGood(a) == Cardinality(goodSet(a)) >= AdoptNeed /\ (StrictAdopt => wrongSet(a) = {})
            adoptBad(a)  == /\ Cardinality(wrongSet(a)) >= AdoptNeed
                            /\ StrictAdopt => goodSet(a) = {}
                            /\ ~adoptGood(a)
        IN  /\ \A a \in SubKeys : adoptGood(a) \/ adoptBad(a)
            /\ bad' = (bad \/ \E a \in SubKeys : adoptBad(a))
            /\ badSeen' = (badSeen \/ \E a \in SubKeys : adoptBad(a) /\ a \cap HonResp # {})
            /\ regs' = regs + 1 /\ stall' = FALSE
            /\ UNCHANGED <<roster, cand, creq, tenure, cur, live, dep, exposed, realV, nLoss, nGone, nCrash, nVote>>

ProveStall == \* 06.2.18：连续满期限没有一笔登记写入
    /\ Keyed /\ ~stall
    /\ CASE StallRule = "zero" -> ~CanReg \/ ByzBlock
         [] OTHER              -> FlowOn /\ (~CanReg \/ ByzBlock)
    /\ StallOracle = "dead" => Dead
    /\ stall' = TRUE
    /\ UNCHANGED <<roster, cand, creq, tenure, cur, live, dep, exposed, realV, ghostV, cntV>>
Deprecate == \* 弃用：全部受保护版本作废，各家销毁份额
    /\ Keyed /\ stall
    /\ dep' = TRUE /\ live' = {}
    /\ node' = [s \in Slots |-> IF node[s] = "down" THEN "down" ELSE "nokey"] /\ seal' = {} /\ bak' = {}
    /\ UNCHANGED <<roster, cand, creq, tenure, cur, stall, exposed, byz, gone, knows, ghostV, cntV>>

Next ==
    \/ Gen \/ PowerLossAll \/ ByzShare \/ Register \/ ProveStall \/ Deprecate
    \/ \E s \in Slots : Crash(s) \/ Start(s) \/ Restore(s) \/ Rebackup(s) \/ LoseSeal(s) \/ GoGone(s)
                        \/ KeyReq(s) \/ Fetch(s) \/ Ready(s)
    \/ \E o \in Ops : LoseBackup(o)
    \/ \E s \in Slots, o \in Ops : Replace(s, o) \/ DaoReplace(s, o) \/ RogueFetch(o, s)

Fair ==
    /\ WF_vars(Gen) /\ WF_vars(ProveStall) /\ WF_vars(Deprecate)
    /\ \A s \in Slots : WF_vars(Start(s)) /\ WF_vars(Restore(s)) /\ WF_vars(Rebackup(s))
                        /\ WF_vars(KeyReq(s)) /\ WF_vars(Fetch(s)) /\ WF_vars(Ready(s))
                        /\ WF_vars(\E o \in Ops : Needed(s) /\ Replace(s, o))
                        /\ WF_vars(\E o \in Ops : DaoReplace(s, o))
FairNoReturn == \* 丢了的备份不会回来、没人到场补做；人还在的机器会重新开，新来的人照做
    /\ WF_vars(Gen) /\ WF_vars(ProveStall) /\ WF_vars(Deprecate)
    /\ \A s \in Slots : WF_vars(Start(s)) /\ WF_vars(KeyReq(s)) /\ WF_vars(Fetch(s)) /\ WF_vars(Ready(s))
                        /\ WF_vars(\E o \in Ops : Needed(s) /\ Replace(s, o))
                        /\ WF_vars(\E o \in Ops : DaoReplace(s, o))
Spec     == Init /\ [][Next]_vars
FairSpec == Spec /\ Fair
FairSpecNoReturn == Spec /\ FairNoReturn

----------------------------------------------------------------------------
TypeOK == /\ roster \in [Slots -> Ops \cup {None}] /\ cand \in [Slots -> Ops \cup {None}]
          /\ creq \in [Slots -> 0..2] /\ seal \subseteq Slots /\ bak \subseteq Ops
          /\ cur \in 0..MaxVer /\ live \subseteq Vers
(* S1 *) TenureOK ==
    /\ \A s \in Slots : roster[s] # None => tenure[roster[s]] = s
    /\ \A x, y \in Slots : (x # y /\ roster[x] # None) => roster[x] # roster[y]
    /\ \A s \in Slots : (cand[s] # None /\ creq[s] > 0) => tenure[cand[s]] = s
(* S2 *) HonestKnowBound == \A o \in Ops \ byz : \A k \in knows[o] : tenure[o] # None /\ k[1] = tenure[o]
(* S3 *) ByzKnowBound == \A k \in UNION {knows[o] : o \in byz} : \E o \in byz : tenure[o] = k[1]
(* S4 保密，逐版本 *) Secrecy == \A v \in Vers : \A C \in SUBSET Ops :
    (byz \subseteq C /\ Cardinality(C) < T) =>
        \E a \in SubKeys : a \cap {k[1] : k \in {x \in UNION {knows[o] : o \in C} : x[2] = v}} = {}
AdvSlots == {k[1] : k \in UNION {knows[o] : o \in byz}}
(* S4b 对手见过的槽位不随换人增长 *) NoAdvGrowth == Cardinality(AdvSlots) <= MaxByz
(* S4c 对手凑齐之前暴露数必已到线 *)
AlarmBeforeBreak == \A v \in live : Cardinality({k[1] : k \in {x \in UNION {knows[o] : o \in byz} : x[2] = v}}) >= T
                                    => Cardinality(exposed[v]) >= RotateAt
(* S5 *) Integrity == Cardinality(byz \cap Range(InitRoster)) < ClaimQ => ~bad
(* S5b *) NoBadWhenSeen == ~badSeen
(* S6 存活 *) KeySurvive == (nLoss + nGone + Cardinality(byz) < AdoptNeed) => ~Dead
DeadImpliesNoReg == Dead => ~CanReg
(* S8 *) DepOnlyAfterStall == dep => stall
(* S10 暴露计数不漏 *)
ExposureSound == \A o \in Ops : \A v \in live :
    LET s == tenure[o] IN (s # None /\ <<s, v>> \in knows[o] /\ roster[s] # o) => s \in exposed[v]

AllServing == Keyed /\ \A s \in Slots : roster[s] # None /\ node[s] = "key"
(* L1 毁钥必然走到弃用 *) DeadLeadsToDep == Dead ~> dep
(* L2 弃用必然走到重建 *) DepRebuild == dep ~> ~dep
(* L3 环境安静后全部槽位回到持钥有钥 *) EventuallyServing == <>[]AllServing
(* 可达性见证（应被违反）：换版、弃用后重建都确实走得到第二个版本 *) W_NoSecond == cur < 2
=============================================================================
