#!/bin/bash
# W108r.  C.2 #11 (CoreV11Grad), #12 (CoreV11Pin), #13 (RForge = d212 in CoreV11D1Auth), #14 (CoreV11Latch),
# #15 (CoreV11Dual / CoreV11Adv / CoreV11GrSet / CoreV11GrBond), #16 (CoreV11Quota).  Serial, <= 420 s each.
cd "$(dirname "$0")/.."; export TMO=420
KV() { mod=$1; n=$2; inv=$3; pr=$4; shift 4; ./gen11.sh "$mod" "$n" "$inv" "$pr" "$@"; }
# ---------------- #14 latch (residues kept): F0 = 4 ("24"), LN = 8 ("563"), RUN = 2 ("7"), cap max(1, ceil(n / 16))
L() { n=$1; inv=$2; pr=$3; shift 3; declare -A K=([F0]=4 [LN]=8 [RUN]=2 [HMAX]=6 [AMAX]=3 [CapOn]=TRUE [DIV]=16 [TMAX]=10 [AdvE]=FALSE
   [LatchMode]='"v10"' [InheritMode]='"both"' [PreConf]='"stop"' [ShrinkMay]=FALSE [OffMay]=TRUE [ReplMay]=TRUE)
  for kv in "$@"; do K[${kv%%=*}]="${kv#*=}"; done; a=(); for k in "${!K[@]}"; do a+=("$k = ${K[$k]}"); done
  ./gen11.sh CoreV11Latch "$n" "$inv" "$pr" "${a[@]}"; }
LI=TypeOK,InvLatchNeedsRun,InvPreLatchNoBlock,InvPostLatchDual,InvDualGateLatched,InvConflictStopNeedsQuorum,InvForgedStops,InvNoNewLeverG
L L11r_latch_base   TypeOK,InvLatchNeedsRun,InvPreLatchNoBlock,InvPostLatchDual,InvDualGateLatched,InvNoForged InvLatchMonotone
L L11_latch_base    $LI,InvNoForged InvLatchMonotone
L L11_latch_shrink  $LI,InvNoForged InvLatchMonotone ShrinkMay=TRUE
L L11_latch_advE    $LI InvLatchMonotone AdvE=TRUE
L L11_latch_advE_shrink $LI InvLatchMonotone AdvE=TRUE ShrinkMay=TRUE
L L11_latch_run3    $LI,InvNoForged InvLatchMonotone RUN=3 TMAX=11
L L11_R10M5a_quorum TypeOK,InvConflictStopNeedsQuorum,InvNoNewLeverG "" AMAX=9 HMAX=0 TMAX=10
L L11x_R10M5a_prelatch_conflict_stop ProbeNoAdvStopPreLatch "" AMAX=9 HMAX=0 TMAX=10
L L11x_R10M5b_postlatch_small_block  ProbeNoPostLatchBlockSmall "" ShrinkMay=TRUE
L L11n_floor_postlatch TypeOK,InvPostLatchDual "" 'LatchMode="floor"' ShrinkMay=TRUE AdvE=TRUE
L L11n_warn_forged     TypeOK,InvForgedStops "" 'PreConf="warn"' AdvE=TRUE
L L11n_v9_from_genesis TypeOK,InvPreLatchNoBlock "" 'LatchMode="v9"'
L L11n_size_only       TypeOK,InvLatchNeedsRun "" 'LatchMode="size"'
MCEXTRA='PFill == InvFillSlow(4)
PLat == latched => w >= 5' L L11_24_fill_slow TypeOK,PFill,PLat ""
# ---------------- #15 dual gate
DU() { n=$1; inv=$2; pr=$3; shift 3; declare -A K=([TTL]=3 [RP]=2 [TMAX]=10 [AdvLayer]='"off"' [GateMode]='"v11"' [RepinMode]='"both"' [Latch0]=FALSE
   [LatchMay]=TRUE [RUNL]=2 [GOff]=TRUE [OldKeys]=TRUE [ConfOn]=TRUE [ConfTTL]=TRUE [Custody]=TRUE)
  for kv in "$@"; do K[${kv%%=*}]="${kv#*=}"; done; a=(); for k in "${!K[@]}"; do a+=("$k = ${K[$k]}"); done
  ./gen11.sh CoreV11Dual "$n" "$inv" "$pr" "${a[@]}"; }
R9="Latch0=TRUE LatchMay=FALSE GOff=FALSE OldKeys=FALSE ConfOn=FALSE Custody=FALSE"
DU U11r_dual_off  TypeOK,InvDualGate,InvSetTtlPair,InvNoFrozenDual "" $R9
DU U11r_dual_advE TypeOK,InvDualGate,InvSetTtlPair "" $R9 'AdvLayer="E"'
DU U11r_dual_advG TypeOK,InvDualGate,InvSetTtlPair "" $R9 'AdvLayer="G"'
DU U11n_single_advE TypeOK,InvDualGate "" $R9 'AdvLayer="E"' 'GateMode="single"'
DU U11n_flags_advG  TypeOK,InvDualGate "" $R9 'AdvLayer="G"' 'GateMode="flags"'
DU U11n_repin_Eonly_frozen TypeOK,InvNoFrozenDual "" $R9 'RepinMode="Eonly"'
UI=TypeOK,InvDualGateLatched,InvForgedNeedsGAbsent,InvSetCustodyG,InvSetTtlPair,InvCrossConflictStopOnly,InvPreLatchAbsentNoBlock
DU U11_dual_off      $UI,InvDualGate,InvNoFrozenDual InvLatchMonotone GOff=FALSE
DU U11_dual_off_goff $UI,InvDualGate InvLatchMonotone
DU U11_dual_advE     $UI InvLatchMonotone 'AdvLayer="E"'
DU U11_dual_advG     $UI,InvDualGate InvLatchMonotone 'AdvLayer="G"'
DU U11_dual_advE_latched $UI,InvDualGate InvLatchMonotone 'AdvLayer="E"' Latch0=TRUE
DU U11_dual_advG_latched $UI,InvDualGate InvLatchMonotone 'AdvLayer="G"' Latch0=TRUE
DU U11p_latch_reachable ProbeNoLatch "" 'AdvLayer="E"'
DU U11o_forged_prelatch_G_absent ProbeNoForgedPreLatch "" 'AdvLayer="E"'
DU U11o_advG_can_stop ProbeNoStop "" 'AdvLayer="G"'
DU U11o_flags_advG_conf TypeOK,InvDualGate "" 'AdvLayer="G"' 'GateMode="flags"'
DU U11n_single_advE_latched TypeOK,InvDualGateLatched "" 'AdvLayer="E"' 'GateMode="single"' Latch0=TRUE
DU U11n_single_custody TypeOK,InvSetCustodyG "" 'AdvLayer="E"' 'GateMode="single"' Latch0=TRUE
DU U11n_conf_no_ttl TypeOK,InvCrossConflictStopOnly "" ConfTTL=FALSE
DU U11n_repin_Eonly TypeOK,InvNoFrozenDual "" 'RepinMode="Eonly"' GOff=FALSE Latch0=TRUE
KV CoreV11Adv AD11_order TypeOK,InvAdvanceOrder "" "CMAX = 6" "ADVMAX = 2" 'AdvMode = "v8"'
KV CoreV11Adv AD11n_latest TypeOK,InvAdvanceOrder "" "CMAX = 6" "ADVMAX = 2" 'AdvMode = "latest"'
KV CoreV11Adv AD11n_split  TypeOK,InvAdvanceOrder "" "CMAX = 6" "ADVMAX = 2" 'AdvMode = "split"'
GS() { n=$1; inv=$2; shift 2; declare -A K=([CAP]=4 [RMAX]=5 [AGE]=2 [SETMAX]=2 [J]=3 [REGMAX]=1 [BMAX]=1 [G0]=2 [DrawMode]='"frozen"' [IndexMode]='"append"')
  for kv in "$@"; do K[${kv%%=*}]="${kv#*=}"; done; a=(); for k in "${!K[@]}"; do a+=("$k = ${K[$k]}"); done
  ./gen11.sh CoreV11GrSet "$n" "$inv" "" "${a[@]}"; }
GS GS11_draw_base TypeOK,InvIndexAppendOnly,InvDrawFrozen
GS GS11_draw_g3   TypeOK,InvIndexAppendOnly,InvDrawFrozen G0=3 RMAX=4 BMAX=2
GS GS11n_live     TypeOK,InvDrawFrozen 'DrawMode="live"'
GS GS11n_reuse    TypeOK,InvIndexAppendOnly 'IndexMode="reuse"'
GS GS11n_reuse_draw TypeOK,InvDrawFrozen 'IndexMode="reuse"'
GB() { n=$1; inv=$2; shift 2; declare -A K=([TTLD]=30 [EVH]=33 [RESP]=8 [UNB]=43 [TP]=1 [TMAX]=70 [OMAX]=1 [XMAX]=3 [HaltMay]=TRUE [MaxHalt]=10
   [HonM]=FALSE [ExOrder]='"first"' [SigTTL]=TRUE [Freeze]=TRUE)
  for kv in "$@"; do K[${kv%%=*}]="${kv#*=}"; done; a=(); for k in "${!K[@]}"; do a+=("$k = ${K[$k]}"); done
  ./gen11.sh CoreV11GrBond "$n" "$inv" "" "${a[@]}"; }
GB GB11_unbond43 TypeOK,InvUnbondG
GB GB11_unbond43_nofreeze TypeOK,InvUnbondG Freeze=FALSE
GB GB11o_unbond35_freeze TypeOK,InvUnbondG UNB=35
GB GB11n_unbond35_nofreeze TypeOK,InvUnbondG UNB=35 Freeze=FALSE
GB GB11n_sig_no_ttl TypeOK,InvUnbondG SigTTL=FALSE
GB GB11_exonerate TypeOK,InvExonerateG,InvUnbondG HonM=TRUE
GB GB11n_slash_first TypeOK,InvExonerateG HonM=TRUE 'ExOrder="slashFirst"'
GB GB11p_unlock ProbeNoUnlock
GB GB11p_slash ProbeNoSlash
# ---------------- #16 quota / G2 / liftBoot / two shards
QT() { n=$1; inv=$2; pr=$3; shift 3; declare -A K=([G]=3 [M]=3 [K]=2 [NH]=2 [BACK]=9 [SUNE]=10 [TMAX]=8 [NSet]='{3, 10, 262}' [Fast]=FALSE [Act2Lo]=0 [Act2Hi]=99
   [AMAX]=2 [HaltOK]=FALSE [LiftMode]='"v11"' [G2Mode]='"v11"' [EligMode]='"v11"' [TightMode]='"v11"' [PerShard]=TRUE [RegLie]=FALSE [ForgePV]=FALSE [ExitMay]=FALSE)
  for kv in "$@"; do K[${kv%%=*}]="${kv#*=}"; done; a=(); for k in "${!K[@]}"; do a+=("$k = ${K[$k]}"); done
  ./gen11.sh CoreV11Quota "$n" "$inv" "$pr" "${a[@]}"; }
QI=TypeOK,InvCapBound,InvLiftNeedsTwo,InvG2NeedsAll,InvNoColdForNewShard,InvTightenF,InvShardWithinOwnQuota,InvNewShardWaitsG
QT Q11_single        $QI TierMonotone,LiftOnce Act2Lo=99 TMAX=10
QT Q11_single_reglie $QI TierMonotone,LiftOnce Act2Lo=99 TMAX=10 RegLie=TRUE
QT Q11_single_forgepv TypeOK,InvCapBound,InvLiftNeedsTwo "" Act2Lo=99 TMAX=8 ForgePV=TRUE RegLie=TRUE
QT Q11n_lift_nocount TypeOK,InvLiftNeedsTwo "" Act2Lo=99 RegLie=TRUE 'LiftMode="nocount"'
QT Q11n_lift_nocount_cap TypeOK,InvCapBound "" Act2Lo=99 ForgePV=TRUE 'LiftMode="nocount"'
QT Q11_two_tiers     TypeOK,InvG2NeedsAll,InvNoColdForNewShard,InvNewShardWaitsG TierMonotone AMAX=0
QT Q11_two_money     $QI TierMonotone,LiftOnce TMAX=6
QT Q11p_lift ProbeNoLift "" TMAX=6
QT Q11p_newopen ProbeNoNewOpen "" AMAX=0
QT Q11p_newwait_tight ProbeNewShardWaitsG1 "" AMAX=0
QT Q11n_g2_self TypeOK,InvG2NeedsAll "" AMAX=0 'G2Mode="self"'
QT Q11n_elig_always TypeOK,InvNoColdForNewShard "" AMAX=0 'EligMode="always"'
QT Q11n_tight_nof TypeOK,InvTightenF "" Act2Lo=99 'TightMode="nof"'
QT Q11o_no_pershard TypeOK,InvShardWithinOwnQuota "" PerShard=FALSE TMAX=6
echo "$(date +%H:%M:%S) NOTE lists/06_c2.sh finished" >> results.log
