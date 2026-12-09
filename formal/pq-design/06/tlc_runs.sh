#!/bin/bash
# 06 各模型的 TLC 运行清单（含全部负控与可达性见证）。只在源机器跑；产物放仓外。
# 用法：RUN=/仓外目录 JAR=/path/tla2tools.jar bash tlc_runs.sh [只跑的组：custody|count|reg|gen]
# 每项时限 TMO 秒，缺省 900；reg 组的 Rbad 约需 20 分钟，须 TMO=1800。
# 约束：nice -n 19，4 worker，-Xmx8g，顺序执行（同一时刻单实例）；-deadlock 关闭死锁报告（预算用尽后的终态不算死锁）。
set -u
: "${RUN:?须给出仓外产物目录}"; : "${JAR:?须给出 tla2tools.jar}"
SRC="$(cd "$(dirname "$0")" && pwd)"; ONLY="${1:-all}"
mkdir -p "$RUN" && cp "$SRC"/Kt*.tla "$SRC"/Kt*.cfg "$RUN"/ && cd "$RUN"
mk() { # name 基准cfg spec "K=V ..." "不变式" "性质"
  sed "s/^SPECIFICATION .*/SPECIFICATION $3/; /^INVARIANTS/,\$d" $2.cfg > $1.cfg
  for kv in $4; do k=${kv%%=*}; v=${kv#*=}; sed -i "s|^    $k = .*|    $k = $v|" $1.cfg; done
  if [ -n "$5" ]; then echo "INVARIANTS" >> $1.cfg; for i in $5; do echo "    $i" >> $1.cfg; done; fi
  if [ -n "${6:-}" ]; then echo "PROPERTIES" >> $1.cfg; for i in $6; do echo "    $i" >> $1.cfg; done; fi
}
run() { # name module
  echo "=== $1 ==="
  timeout ${TMO:-900} nice -n 19 java -Xmx8g -XX:+UseParallelGC -cp $JAR tlc2.TLC -workers 4 -deadlock -config $1.cfg -metadir $RUN/st_$1 $2.tla > $1.log 2>&1
  echo "exit $?" >> $1.log
  grep -E "Error:|is violated|were violated|No error has been found|distinct states found|^exit [0-9]+|Finished in" $1.log | tail -5
  rm -rf $RUN/st_$1 $RUN/*_TTrace_*
}
if [ $ONLY = all ] || [ $ONLY = custody ]; then
ALL="TypeOK TenureOK HonestKnowBound ByzKnowBound Secrecy NoAdvGrowth AlarmBeforeBreak Integrity NoBadWhenSeen KeySurvive DeadImpliesNoReg DepOnlyAfterStall ExposureSound"
c() { mk $1 KtCustody $2 "$3" "$4" "${5:-}"; run $1 KtCustody; }
c S0   Spec "" "$ALL"
c SB   Spec "MaxByz=1 MaxLoss=0 MaxReg=2" "$ALL"
c SP   Spec "Pool={c1,c2,c3} MaxByzPool=3 MaxLoss=0 MaxCrash=0 MaxGone=1 MaxVote=2 MaxReg=0" "$ALL"
c SV   Spec "MaxLoss=0 MaxCrash=0 MaxVote=3 MaxVer=2 RotateAt=2" "$ALL"
c S2s  Spec "MaxByz=2 MaxLoss=0 MaxCrash=0" "$ALL"
c SD   Spec "MaxLoss=0 MaxCrash=0 MaxVote=0 MaxGone=2 MaxVer=2 MaxReg=0" "$ALL"
c N5on Spec "SealOn=FALSE MaxVote=2 MaxReg=0" "KeySurvive"
# 可达性见证（应被违反）
c W_rot Spec "MaxLoss=0 MaxCrash=0 MaxVote=3 MaxVer=2 RotateAt=2" "W_NoSecond"
c W_dep Spec "MaxLoss=0 MaxCrash=0 MaxVote=0 MaxGone=2 MaxVer=2 MaxReg=0" "W_NoSecond"
# 负控
c N1   Spec "TenureCheck=FALSE MaxLoss=0 MaxCrash=0 MaxVote=2 MaxReg=0" "HonestKnowBound"
c N2   Spec "DeliverCheck=FALSE MaxByz=1 MaxLoss=0 MaxCrash=0 MaxVote=0 MaxReg=0" "ByzKnowBound"
c N3   Spec "MaxByz=2 ClaimQ=3 MaxLoss=0 MaxVote=0" "Integrity"
c N3b  Spec "StrictAdopt=FALSE MaxByz=2 MaxLoss=0 MaxCrash=0 MaxVote=0" "NoBadWhenSeen"
c N4   Spec "BackupOn=FALSE SealOn=FALSE MaxLoss=0 MaxVote=0 MaxReg=0" "KeySurvive"
c N5   Spec "CapOn=FALSE SealOn=FALSE MaxVote=2 MaxReg=0" "KeySurvive"
c N7   Spec "ExposeOn=FALSE MaxLoss=0 MaxCrash=0 MaxReg=0" "ExposureSound"
c N9   Spec "Pool={c1,c2,c3} VoteOn=FALSE MaxByzPool=3 MaxLoss=0 MaxCrash=0 MaxVote=2 MaxReg=0" "NoAdvGrowth"
# 活性
L='StallOracle="dead" VoteNeededOnly=TRUE MaxReg=0'
c L3   FairSpec "$L HumanOn=FALSE MaxLoss=0 MaxCrash=2" "TypeOK" "EventuallyServing"
c L3s  FairSpec "$L MaxLoss=1 MaxCrash=2" "TypeOK" "EventuallyServing"
c N10  FairSpec "$L HumanOn=FALSE SealOn=FALSE MaxLoss=0 MaxCrash=1" "TypeOK" "EventuallyServing"
c L1   FairSpec "$L SealOn=FALSE MaxLoss=3 MaxVer=2 FlowOn=FALSE" "TypeOK" "DeadLeadsToDep DepRebuild EventuallyServing"
c L1nr FairSpecNoReturn "$L SealOn=FALSE MaxLoss=3 MaxVer=2 FlowOn=FALSE" "TypeOK" "DeadLeadsToDep DepRebuild"
c N6b  FairSpecNoReturn "$L StallRule=\"b\" SealOn=FALSE MaxLoss=3 MaxVer=2 FlowOn=FALSE" "TypeOK" "DeadLeadsToDep"
G='Pool={c1,c2,c3} MaxLoss=0 MaxCrash=0 MaxVer=2 FlowOn=FALSE'
c LG1  FairSpecNoReturn "$L $G MaxGone=1" "TypeOK" "EventuallyServing"
c LG3  FairSpecNoReturn "$L $G MaxGone=3" "TypeOK" "DeadLeadsToDep DepRebuild EventuallyServing"
c NL_dao FairSpecNoReturn "$L $G MaxGone=3 DaoListOn=FALSE" "TypeOK" "DepRebuild"
c NL_norep FairSpecNoReturn "$L $G MaxGone=1 ReplaceOn=FALSE DaoListOn=FALSE" "TypeOK" "EventuallyServing"
fi
if [ $ONLY = all ] || [ $ONLY = count ]; then
CALL="TypeOK KeySurvive DeadImpliesNoReg DepOnlyAfterStall"
k() { mk $1 KtCustodyCount $2 "$3" "$4" "${5:-}"; run $1 KtCustodyCount; }
k C12      Spec "" "$CALL NeverDead"
k C12a     Spec "MaxLoss=2 MaxGone=1" "$CALL NeverDead"
k C12tight Spec "MaxLoss=4" "TypeOK NeverDead"
k C_capon  Spec "MaxLoss=1 MaxVote=6 MaxVer=1" "TypeOK KeySurvive NeverDead"
k CL12     FairSpec 'StallOracle="dead" MaxLoss=6 MaxVote=2 FlowOn=FALSE' "TypeOK DeadImpliesNoReg" "DeadLeadsToDep DepRebuild EventuallyServing"
k CL12nr   FairSpecNoReturn 'StallOracle="dead" MaxLoss=6 MaxVote=2 FlowOn=FALSE' "TypeOK" "DeadLeadsToDep DepRebuild"
k CL12g    FairSpecNoReturn 'StallOracle="dead" MaxLoss=0 MaxGone=6 MaxVote=0 MaxCrash=0 FlowOn=FALSE' "TypeOK" "DeadLeadsToDep DepRebuild EventuallyServing"
# 负控
k CN_dao   FairSpecNoReturn 'StallOracle="dead" MaxLoss=0 MaxGone=6 MaxVote=0 MaxCrash=0 FlowOn=FALSE DaoListOn=FALSE' "TypeOK" "DepRebuild"
k CN_mem   Spec "BackupOn=FALSE MaxLoss=0 MaxVote=0 MaxVer=1" "TypeOK NeverDead"
k CN_flow  FairSpecNoReturn 'StallOracle="dead" StallRule="b" FlowOn=FALSE MaxLoss=6 MaxVote=0' "TypeOK" "DeadLeadsToDep"
k CN_cap   Spec "CapOn=FALSE MaxLoss=1 MaxVote=6 MaxVer=1" "TypeOK KeySurvive"
fi
if [ $ONLY = all ] || [ $ONLY = reg ]; then
RALL="FaceCapOK DocBound SeatBound"; ONE="NDocs=1"
g() { mk $1 KtReg Spec "$2" "$3" "${4:-}"; run $1 KtReg; }
g R0 "" "$RALL" "NoGap"
g R1doc "$ONE" "$RALL" "NoGap"
g R3doc "NDocs=3 MaxDep=1" "$RALL" "NoGap"
g Rstop "Marks={\"iss\"} MaxClk=2 MaxVer=2 MaxRot=0 MaxDep=1" "$RALL StopSound" "NoGap StopExact"
g Rimp "Persons={p1,p2} NDocs=1 ImpostorOn=TRUE Marks={\"iss\"} MaxClk=2 MaxVer=2 MaxRot=0 MaxDep=1" "StopSound" "NoGap StopExact"
VM='Marks={"ver"} Vers={1,2}'; CH="StopSound RecoverOK"
g Rver "$VM MaxClk=1 MaxVer=2 MaxRot=0 MaxDep=1" "$RALL $CH" "NoGap StopExact"
g Rboth "$ONE Marks={\"iss\",\"ver\"} Vers={1,2} MaxClk=1 MaxVer=2 MaxRot=0 MaxDep=1" "$RALL $CH" "NoGap StopExact"
g Rbad "$VM BadVer=TRUE Persons={p1,p2} NDocs=1 MaxClk=1 MaxVer=2 MaxRot=0 MaxDep=1" "$CH VerCleared" "NoGap StopExact"
g Rbadrot "$VM BadVer=TRUE Persons={p1,p2} NDocs=1 MaxClk=1 MaxVer=2 MaxRot=1 MaxDep=0" "$CH VerCleared" "NoGap StopExact"
g Rclaim "$ONE ClaimOn=TRUE MaxRot=0" "$RALL ClaimBound"
# 负控
g RN_hold "$ONE HoldOn=FALSE" "DocBound"
g RN_lapsed "$ONE HoldLapsed=FALSE" "DocBound"
g RN_win "$ONE SingleWin=FALSE" "DocBound"
g RN_scope "$ONE Scope=\"cur\"" "DocBound"
g RN_cap "NDocs=3 MaxDep=1 CapOn=FALSE" "FaceCapOK"
g RN_face "Persons={p1,p2} NDocs=2 Cap=1 MaxVer=2 MaxRot=0 MaxDep=1 FaceCheck=FALSE" "FaceCapOK"
g RN_seat "$ONE SeatFollow=FALSE" "SeatBound"
g RN_snap "$ONE ClaimOn=TRUE MaxRot=0 SnapshotOn=FALSE" "ClaimBound"
g RN_verread "$ONE $VM VerRead=FALSE MaxClk=1 MaxVer=1 MaxRot=0 MaxDep=0" "StopSound"
g RN_occ "$VM BadVer=TRUE OccCancelled=TRUE Persons={p1,p2} NDocs=1 MaxClk=1 MaxVer=1 MaxRot=0 MaxDep=0" "RecoverOK"
# 可达性见证（应被违反）
g RW_retake "$VM BadVer=TRUE Persons={p1,p2} NDocs=1 MaxClk=1 MaxVer=1 MaxRot=0 MaxDep=0" "W_Retake"
g RW_window "$VM BadVer=TRUE Persons={p1,p2} NDocs=1 MaxClk=1 MaxVer=2 MaxRot=0 MaxDep=1" "W_Window"
g RW_two "MaxVer=2 MaxRot=0 MaxDep=1" "W_Two"
g RW_carry "$ONE" "W_Carry"
g RW_revive "$ONE Marks={\"iss\"} MaxClk=2 MaxVer=1 MaxRot=0 MaxDep=0" "W_Revive"
g RW_squat "Persons={p1,p2} NDocs=1 ImpostorOn=TRUE MaxVer=2 MaxRot=0 MaxDep=1" "W_Squat"
fi
if [ $ONLY = all ] || [ $ONLY = gen ]; then
BI="HonestNeverCited DoneIsRight"
b() { mk $1 KtGen $2 "$3" "$4" "${5:-}"; run $1 KtGen; }
b B1 Spec "" "$BI"
b B2 Spec "MaxByzTotal=2 MaxPress=0" "$BI"
b BL FairSpec "" "HonestNeverCited" "EventuallyDone"
b BLs FairSpec "MaxPress=0" "HonestNeverCited" "EventuallyDone"
b BN_receipt Spec "ReceiptCheck=FALSE" "HonestNeverCited"
b BN_digest Spec "DigestFirst=FALSE" "HonestNeverCited"
b BN_novote FairSpec "VoteOn=FALSE" "HonestNeverCited" "EventuallyDone"
fi
echo ALLDONE
