------------------------- MODULE KtCustodyCount -------------------------
(* 06 查重密钥的计数模型：生产规模（N = 12，HoldSize = 6，AdoptNeed = 4）下核“存活”“毁钥必弃用”“弃用必重建”。
   槽位可互换：某把子钥无可用副本 <=> 无副本槽位数 >= h；每把子钥有 >= q 个载钥持有者 <=> 未载钥槽位数 <= h - q。
   因此只记各类槽位的个数。不含恶意者与保密性质（由全结构模型 KtCustody 与组合穷举覆盖）。

   槽位类别（和为 N）：
     e    空缺（含候任尚未就位）
     hkb  在任：节点载钥、运营者有离线备份
     hk0  在任：节点载钥、无备份
     hb   在任：节点未载钥（停机或刚重启）、有备份
     hz   在任：一份副本都没有
     gz   在任：运营者去世或永久失联（无副本，也不会来参加生成）
     r    在任：没有现行版本（创世生成之前、弃用之后），无钥可言 *)
EXTENDS Naturals

CONSTANTS N, HoldSize, AdoptNeed,
          MaxLoss,       \* 备份被毁次数上限
          MaxGone,       \* 运营者永久失联人数上限
          MaxVote,       \* 对仍有副本的在任者附议换下的次数上限
          MaxCrash,      \* 崩溃 / 全体断电次数上限
          MaxVer,
          BackupOn, CapOn, DaoListOn, StallRule,
          FlowOn,        \* 是否有用户来试登记
          StallOracle    \* "any" / "dead"，含义同 KtCustody

VARIABLES e, hkb, hk0, hb, hz, gz, r, ver, dep, stall, nLoss, nGone, nVote, nCrash
vars == <<e, hkb, hk0, hb, hz, gz, r, ver, dep, stall, nLoss, nGone, nVote, nCrash>>

T        == N - HoldSize + 1
Keyed    == hkb + hk0                 \* 真实载钥的槽位
NoCopy   == e + hz + gz               \* 既无载钥也无备份
People   == hkb + hk0 + hb + hz       \* 人还在的在任者（可附议）
CanReg   == (N - Keyed) <= HoldSize - AdoptNeed
Live     == ver > 0 /\ ~dep
Dead     == Live /\ NoCopy >= HoldSize

Init == /\ e = 0 /\ hkb = 0 /\ hk0 = 0 /\ hb = 0 /\ hz = 0 /\ gz = 0 /\ r = N
        /\ ver = 0 /\ dep = FALSE /\ stall = FALSE /\ nLoss = 0 /\ nGone = 0 /\ nVote = 0 /\ nCrash = 0

U(S) == UNCHANGED S

Gen == /\ (ver = 0 \/ dep) /\ ver < MaxVer /\ r = N        \* 12 槽都在任且到场
       /\ ver' = ver + 1 /\ dep' = FALSE /\ stall' = FALSE /\ r' = 0
       /\ IF BackupOn THEN hkb' = N /\ hk0' = 0 ELSE hkb' = 0 /\ hk0' = N
       /\ U(<<e, hb, hz, gz, nCrash, nLoss, nGone, nVote>>)

CrashB == Live /\ nCrash < MaxCrash /\ nCrash' = nCrash + 1 /\ hkb > 0 /\ hkb' = hkb - 1 /\ hb' = hb + 1
          /\ U(<<e, hk0, hz, gz, r, ver, dep, stall, nLoss, nGone, nVote>>)
Crash0 == Live /\ nCrash < MaxCrash /\ nCrash' = nCrash + 1 /\ hk0 > 0 /\ hk0' = hk0 - 1 /\ hz' = hz + 1
          /\ U(<<e, hkb, hb, gz, r, ver, dep, stall, nLoss, nGone, nVote>>)
PowerLossAll == Live /\ nCrash < MaxCrash /\ nCrash' = nCrash + 1
          /\ (hkb + hk0 > 0) /\ hkb' = 0 /\ hk0' = 0 /\ hb' = hb + hkb /\ hz' = hz + hk0
          /\ U(<<e, gz, r, ver, dep, stall, nLoss, nGone, nVote>>)
Restore == Live /\ hb > 0 /\ hb' = hb - 1 /\ hkb' = hkb + 1
          /\ U(<<nCrash, e, hk0, hz, gz, r, ver, dep, stall, nLoss, nGone, nVote>>)
BackupAgain == Live /\ BackupOn /\ hk0 > 0 /\ hk0' = hk0 - 1 /\ hkb' = hkb + 1
          /\ U(<<nCrash, e, hb, hz, gz, r, ver, dep, stall, nLoss, nGone, nVote>>)
LoseBakK == Live /\ nLoss < MaxLoss /\ hkb > 0 /\ hkb' = hkb - 1 /\ hk0' = hk0 + 1 /\ nLoss' = nLoss + 1
          /\ U(<<nCrash, e, hb, hz, gz, r, ver, dep, stall, nGone, nVote>>)
LoseBakB == Live /\ nLoss < MaxLoss /\ hb > 0 /\ hb' = hb - 1 /\ hz' = hz + 1 /\ nLoss' = nLoss + 1
          /\ U(<<nCrash, e, hkb, hk0, gz, r, ver, dep, stall, nGone, nVote>>)
(* 运营者去世、永久失联：机器停、备份无人能取 *)
GoneK == Live /\ nGone < MaxGone /\ hkb > 0 /\ hkb' = hkb - 1 /\ gz' = gz + 1 /\ nGone' = nGone + 1
          /\ U(<<nCrash, e, hk0, hb, hz, r, ver, dep, stall, nLoss, nVote>>)
GoneR == ~Live /\ nGone < MaxGone /\ r > 0 /\ r' = r - 1 /\ gz' = gz + 1 /\ nGone' = nGone + 1
          /\ U(<<nCrash, e, hkb, hk0, hb, hz, ver, dep, stall, nLoss, nVote>>)

(* 换人附议：T 名在任者（人还在即可）；有现行版本时空缺不超过 h - q *)
CapOK == CapOn => e + 1 <= HoldSize - AdoptNeed
VoteKB == Live /\ nVote < MaxVote /\ hkb > 0 /\ People - 1 >= T /\ CapOK
          /\ hkb' = hkb - 1 /\ e' = e + 1 /\ nVote' = nVote + 1
          /\ U(<<nCrash, hk0, hb, hz, gz, r, ver, dep, stall, nLoss, nGone>>)
VoteB  == Live /\ nVote < MaxVote /\ hb > 0 /\ People - 1 >= T /\ CapOK
          /\ hb' = hb - 1 /\ e' = e + 1 /\ nVote' = nVote + 1
          /\ U(<<nCrash, hkb, hk0, hz, gz, r, ver, dep, stall, nLoss, nGone>>)
VoteZ  == Live /\ hz > 0 /\ People - 1 >= T /\ CapOK /\ hz' = hz - 1 /\ e' = e + 1      \* 失尽副本者：换下（可由本人回原槽）
          /\ U(<<nCrash, hkb, hk0, hb, gz, r, ver, dep, stall, nLoss, nGone, nVote>>)
VoteG  == Live /\ gz > 0 /\ People >= T /\ CapOK /\ gz' = gz - 1 /\ e' = e + 1          \* 去世者
          /\ U(<<nCrash, hkb, hk0, hb, hz, r, ver, dep, stall, nLoss, nGone, nVote>>)
(* 候任就位：本槽每把子钥都另有一个载钥持有者 <=> 载钥槽位 >= T *)
Fill == Live /\ e > 0 /\ Keyed >= T /\ e' = e - 1
         /\ (IF BackupOn THEN hkb' = hkb + 1 /\ hk0' = hk0 ELSE hk0' = hk0 + 1 /\ hkb' = hkb)
         /\ U(<<nCrash, hb, hz, gz, r, ver, dep, stall, nLoss, nGone, nVote>>)

Register == Live /\ CanReg /\ stall /\ stall' = FALSE
        /\ U(<<nCrash, e, hkb, hk0, hb, hz, gz, r, ver, dep, nLoss, nGone, nVote>>)
StallCond == CASE StallRule = "zero" -> ~CanReg                  \* 06.2.18：连续满期限没有一笔登记写入
               [] OTHER              -> FlowOn /\ ~CanReg        \* 负控：只在有人来试时才看得见
ProveStall == Live /\ ~stall /\ StallCond /\ (StallOracle = "dead" => Dead) /\ stall' = TRUE
        /\ U(<<nCrash, e, hkb, hk0, hb, hz, gz, r, ver, dep, nLoss, nGone, nVote>>)
Deprecate == Live /\ stall /\ dep' = TRUE /\ r' = hkb + hk0 + hb + hz        \* 各家销毁份额
        /\ hkb' = 0 /\ hk0' = 0 /\ hb' = 0 /\ hz' = 0
        /\ U(<<nCrash, e, gz, ver, stall, nLoss, nGone, nVote>>)
(* 没有现行版本时换人：T 名在任者附议，或宪法类决议（弃用决议须随附名单）；候任提交就位即在任 *)
DepVote == ~Live /\ gz > 0 /\ r >= T /\ gz' = gz - 1 /\ e' = e + 1
        /\ U(<<nCrash, hkb, hk0, hb, hz, r, ver, dep, stall, nLoss, nGone, nVote>>)
DaoList == ~Live /\ DaoListOn /\ gz > 0 /\ gz' = gz - 1 /\ e' = e + 1
        /\ U(<<nCrash, hkb, hk0, hb, hz, r, ver, dep, stall, nLoss, nGone, nVote>>)
DepFill == ~Live /\ e > 0 /\ e' = e - 1 /\ r' = r + 1
        /\ U(<<nCrash, hkb, hk0, hb, hz, gz, ver, dep, stall, nLoss, nGone, nVote>>)

Recover == Restore \/ BackupAgain \/ Fill \/ VoteZ \/ VoteG \/ DepVote \/ DaoList \/ DepFill
Env     == CrashB \/ Crash0 \/ PowerLossAll \/ LoseBakK \/ LoseBakB \/ GoneK \/ GoneR
Gov     == VoteKB \/ VoteB \/ Register \/ ProveStall \/ Deprecate \/ Gen
Next    == Recover \/ Env \/ Gov

Spec == Init /\ [][Next]_vars
NewFair == WF_vars(ProveStall) /\ WF_vars(Deprecate) /\ WF_vars(Gen) /\ WF_vars(Fill)
           /\ WF_vars(VoteZ) /\ WF_vars(VoteG) /\ WF_vars(DepVote) /\ WF_vars(DaoList) /\ WF_vars(DepFill)
FairSpec == Spec /\ NewFair /\ WF_vars(Restore) /\ WF_vars(BackupAgain)
(* 不假设失钥或停机的运营者会回来 *)
FairSpecNoReturn == Spec /\ NewFair

Sum == e + hkb + hk0 + hb + hz + gz + r
TypeOK == Sum = N /\ ver \in 0..MaxVer
(* 存活：永久失去全部副本的槽位（备份被毁、运营者去世）< q 时不毁钥（附议造成的空缺由上限限在 h - q 以内） *)
KeySurvive == (nLoss + nGone < AdoptNeed) => ~Dead
DeadImpliesNoReg == Dead => ~CanReg
NeverDead == ~Dead
DepOnlyAfterStall == dep => stall
(* 毁钥必然走到弃用；弃用必然走到新版本生成 *)
DeadLeadsToDep == Dead ~> dep
DepRebuild == dep ~> (~dep \/ ver = MaxVer)
(* 环境预算用尽后，全部槽位回到载钥且有备份；或已重建到版本上限 *)
EventuallyServing == <>[](hkb = N \/ (dep /\ ver = MaxVer))
=============================================================================
