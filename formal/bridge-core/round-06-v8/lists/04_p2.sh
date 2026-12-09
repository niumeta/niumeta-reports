#!/bin/bash
# PRIORITY 2: appendix C.2 #19 (run-off as a view), #20 / #21 (liftBoot shard count, G2b), #26 / #27 (re-pin age, 4 slots),
# #28 (D_w), #30 (advanceSets ascending), #31 (cumulative loss regression).  Negative controls first in each block.
cd "$(dirname "$0")/.."; export TMO=900
g() { ./gen8.sh "$@"; }
# ---------- #19 ----------
ALL7=InvSunsetNoExtend,InvSunsetEitherFirst,InvNoDepAfterHeight,InvTierDeterministic,InvOpenKofM,InvRunoffExitReachable,InvNoOneWay,InvNoG2Single
ALL8=InvSunsetFixed,InvSunsetCurrent,InvTierDeterministic,InvOpenKofM,InvRunoffExitReachable,InvNoOneWay,InvNoG2Single
./tier8.sh T8r_v7_base $ALL7 TierMonotone RunoffMode=v7
./tier8.sh T8n_v7_g1latch InvSunsetCurrent "" RunoffMode=v7
./tier8.sh T8n_noF InvSunsetCurrent "" RunoffMode=v8noF
./tier8.sh T8n_govextend InvSunsetFixed "" Mut=GovExtend
./tier8.sh T8n_degradeback "" TierMonotone8 Mut=DegradeBack
./tier8.sh T8p_colddep ProbeNoColdDepAfterSunset ""
./tier8.sh T8p_g1 ProbeNoG1 ""
./tier8.sh T8_base $ALL8 TierMonotone8
./tier8.sh T8_multi $ALL8 TierMonotone8 MultiShard=TRUE
./tier8.sh T8_skip1 $ALL8 TierMonotone8 SkipBud=1
./tier8.sh T8_live InvOpenLive,$ALL8 TierMonotone8 SkipBud=0 HaltOK=FALSE 'NSet={20}' SUN=9
./tier8.sh T8_live262 InvOpenLive,$ALL8 TierMonotone8 SkipBud=0 HaltOK=FALSE 'NSet={20, 262}' SUN=9
./tier8.sh T8_fastchain $ALL8 TierMonotone8 FastChain=TRUE
# ---------- #20 / #21 ----------
v() { name="$1"; invs="$2"; props="$3"; shift 3; ./gen8.sh CoreV8Vault "$name" "TypeOK,$invs" "$props" "TLOCK = 21" "TMAX = 50" "CAPU = 2" "$@"; }
v U8n_liftnocheck_forged InvLiftNeedsShards "" "LiftCheck = FALSE" "G2b = TRUE" "RegLie = TRUE" "D1Cap = FALSE" "MultiOK = FALSE"
v U8n_liftnocheck_ceiling InvNoLiftForged "" "LiftCheck = FALSE" "G2b = TRUE" "RegLie = TRUE" "D1Cap = FALSE" "MultiOK = FALSE"
v U8n_noG2b_dep InvNoDepositPendingHot "" "LiftCheck = TRUE" "G2b = FALSE" "RegLie = FALSE" "D1Cap = TRUE" "MultiOK = FALSE"
v U8n_noG2b_loss InvNoPublicPeriodLoss "" "LiftCheck = TRUE" "G2b = FALSE" "RegLie = FALSE" "D1Cap = TRUE" "MultiOK = FALSE"
UI=InvLiftNeedsShards,InvNoLiftForged,InvBootDepositCap,InvNoDepositPendingHot,InvNoPublicPeriodLoss
v U8_forged_single $UI BootLatched "LiftCheck = TRUE" "G2b = TRUE" "RegLie = TRUE" "D1Cap = FALSE" "MultiOK = FALSE"
v U8_fullcapture   $UI BootLatched "LiftCheck = TRUE" "G2b = TRUE" "RegLie = TRUE" "D1Cap = TRUE" "MultiOK = FALSE"
v U8_honest_multi  $UI BootLatched "LiftCheck = TRUE" "G2b = TRUE" "RegLie = FALSE" "D1Cap = FALSE" "MultiOK = TRUE"
v U8p_fullcapture_lift ProbeNoLift "" "LiftCheck = TRUE" "G2b = TRUE" "RegLie = TRUE" "D1Cap = TRUE" "MultiOK = FALSE"
v U8p_badhot ProbeNoBadHot "" "LiftCheck = TRUE" "G2b = TRUE" "RegLie = TRUE" "D1Cap = TRUE" "MultiOK = FALSE"
# ---------- #30 ----------
g CoreV8Adv A8n_max InvNoLostWindow,InvCursor "" "W = 6" "ADV = 2" 'Mode = "max"'
g CoreV8Adv A8_asc_adv2 InvNoLostWindow,InvCursor "" "W = 8" "ADV = 2" 'Mode = "asc"'
g CoreV8Adv A8_asc_adv8 InvNoLostWindow,InvCursor "" "W = 12" "ADV = 8" 'Mode = "asc"'
# ---------- #28 ----------
g CoreV8Dw X8n_v7_cap  TypeOK,InvNoCapExceeded "" "NSet = {231, 232}" 'Mode = "v7"' "CMAX = 50"
g CoreV8Dw X8n_v7_leaf TypeOK,InvLeafPayable "" "NSet = {231, 232}" 'Mode = "v7"' "CMAX = 50"
g CoreV8Dw X8n_v7_edge TypeOK,InvNoCapExceeded "" "NSet = {20}" 'Mode = "v7"' "CMAX = 50"
g CoreV8Dw X8o_v7_cascade TypeOK,InvNoCascade2 "" "NSet = {20, 231, 232}" 'Mode = "v7"' "CMAX = 50"
g CoreV8Dw X8_v8 TypeOK,InvNoCapExceeded,InvLeafPayable "" "NSet = {20, 116, 231, 232}" 'Mode = "v8"' "CMAX = 50"
# ---------- #27 ----------
rp() { name="$1"; invs="$2"; props="$3"; shift 3; ./gen8.sh CoreV8Repin "$name" "TypeOK,$invs" "$props" "$@"; }
P3='PD = {2, 9, 16}'
rp P8n_slot1_vb3_vl1 InvRepinLands "" "$P3" "SLOTS = 1" "VB = 3" "VRP = 0" "VADD = 0" "VCAP = 9" "VLAT = 1" 'Install = "later"' 'ExecOrder = "all"'
rp P8_slot1_vb3_vl0  InvRepinLands,InvSlotFree "" "$P3" "SLOTS = 1" "VB = 3" "VRP = 0" "VADD = 0" "VCAP = 9" "VLAT = 0" 'Install = "later"' 'ExecOrder = "all"'
rp P8n_slot1_vb4_vl0 InvRepinLands "" "$P3" "SLOTS = 1" "VB = 4" "VRP = 0" "VADD = 0" "VCAP = 9" "VLAT = 0" 'Install = "later"' 'ExecOrder = "all"'
rp P8n_anyinstall InvLaterPin "" "$P3" "SLOTS = 4" "VB = 2" "VRP = 0" "VADD = 0" "VCAP = 9" "VLAT = 0" 'Install = "any"' 'ExecOrder = "one"'
for vb in 3 5 6; do rp P8_slot4_vb${vb}_vl0 InvRepinLands,InvSlotFree,InvLaterPin PinMonotone "$P3" "SLOTS = 4" "VB = $vb" "VRP = 0" "VADD = 0" "VCAP = 9" "VLAT = 0" 'Install = "later"' 'ExecOrder = "all"'; done
for vb in 4 5; do rp P8_slot4_vb${vb}_vl1 InvRepinLands,InvSlotFree,InvLaterPin PinMonotone "$P3" "SLOTS = 4" "VB = $vb" "VRP = 0" "VADD = 0" "VCAP = 9" "VLAT = 1" 'Install = "later"' 'ExecOrder = "all"'; done
rp P8_slot4_one_order InvRepinLands,InvSlotFree,InvLaterPin PinMonotone "$P3" "SLOTS = 4" "VB = 5" "VRP = 0" "VADD = 0" "VCAP = 9" "VLAT = 0" 'Install = "later"' 'ExecOrder = "one"'
# the weekly supply of an adversary that is class m in every epoch: one chain (bank 4, +1 / week), two chains (bank 8, +2 / week)
rp P8w_chain1_vl0 InvRepinLands "" "$P3" "SLOTS = 4" "VB = 0" "VRP = 7" "VADD = 1" "VCAP = 4" "VLAT = 0" 'Install = "later"' 'ExecOrder = "all"'
rp P8w_chain1_vl1 InvRepinLands "" "$P3" "SLOTS = 4" "VB = 0" "VRP = 7" "VADD = 1" "VCAP = 4" "VLAT = 1" 'Install = "later"' 'ExecOrder = "all"'
rp P8w_chain2_vl0 InvRepinLands "" "$P3" "SLOTS = 4" "VB = 0" "VRP = 7" "VADD = 2" "VCAP = 8" "VLAT = 0" 'Install = "later"' 'ExecOrder = "all"'
rp P8w_chain1_early InvRepinLands "" "PD = {0, 7, 14}" "SLOTS = 4" "VB = 0" "VRP = 7" "VADD = 1" "VCAP = 4" "VLAT = 0" 'Install = "later"' 'ExecOrder = "all"'
# ---------- #26 ----------
S=InvConsumeWitnessed,InvBASetsFromWitnessed,InvBAStall,InvUnbond,InvUnbondT,InvUnbondM,InvAnchorAge,InvLatch,InvNoPreOpenExit,InvNoOneWay,InvBootPerCkpt
A="ExitRule=v6 KK=0 CapG=FALSE"
./ba8.sh B8r_v7_repin_at26 InvNoExit $A Lucky=99 NoRelent=TRUE PoolFix=1 Repin=on RpAt=26 RpPropMax=99 RpExecMax=99 UNBM=32
./ba8.sh S8n_repin_noage $S,InvNoAutoRecover Lucky=99 NoRelent=TRUE PoolFix=10 Repin=on RpPropMax=99 RpExecMax=99
./ba8.sh S8n_repin_v7bound $S,InvNoAutoRecover Lucky=99 NoRelent=TRUE PoolFix=10 Repin=on RpPropMax=99 RpExecMax=99 UNBM=32
./ba8.sh S8_repin $S,InvNoAutoRecover Lucky=99 NoRelent=TRUE PoolFix=10 Repin=on
./ba8.sh S8o_repin_unb41 InvUnbondM Lucky=99 NoRelent=TRUE PoolFix=10 Repin=on UNBM=41
./ba8.sh S8_repin_execonly $S,InvNoAutoRecover Lucky=99 NoRelent=TRUE PoolFix=10 Repin=on RpPropMax=99
for at in 17 18 19; do ./ba8.sh B8_repin_at$at InvNoExit,InvUnbondM,InvAnchorAge $A Lucky=99 NoRelent=TRUE PoolFix=1 Repin=on RpAt=$at; done
./ba8.sh B8_repin_at18_lag1 InvNoExit $A Lucky=99 NoRelent=TRUE PoolFix=1 Repin=on RpAt=18 RpLag=1
./ba8.sh B8_repin_at16_lag2 InvNoExit,InvUnbondM $A Lucky=99 NoRelent=TRUE PoolFix=1 Repin=on RpAt=16 RpLag=2
./ba8.sh B8_repin_at16_lag3 InvNoExit $A Lucky=99 NoRelent=TRUE PoolFix=1 Repin=on RpAt=16 RpLag=3
# regressions of the round-5 synthesis runs under the v8 module (re-pin off: must equal round 5)
./ba8.sh S8r_halt45_wl2 $S HaltMax=45 WLag=2
# ---------- #31 ----------
Q() { local name="$1" invs="$2"; shift 2
  declare -A P=( [NH]=3 [NSet]='{4, 9, 20, 232}' [QMode]='"min"' [FloorAlways]=FALSE [DMode]='"max"' [PayMode]='"min"' [CapG]=TRUE [Breach]=FALSE [DepAfter]=FALSE [Honest]=TRUE )
  for kv in "$@"; do k="${kv%%=*}"; val="${kv#*=}"; case "$k" in QMode|DMode|PayMode) val="\"$val\"";; esac; P[$k]="$val"; done
  args=(); for k in NH NSet QMode FloorAlways DMode PayMode CapG Breach DepAfter Honest; do args+=("$k = ${P[$k]}"); done
  ./gen8.sh CoreV7Quota "$name" "TypeOK,$invs" "" "${args[@]}"; }
QALL=InvBootDepositCap,InvBootOutflowRate,InvBootPerCkpt,InvDrainCapacity,InvNHatSmoothing
Q Q8_breach_dep $QALL Breach=TRUE DepAfter=TRUE 'NSet={20}' Honest=FALSE
Q Q8o_breach_dep_loss InvLossBound Breach=TRUE DepAfter=TRUE 'NSet={20}' Honest=FALSE
Q Q8o_breach_dep_lossq InvLossQuota Breach=TRUE DepAfter=TRUE 'NSet={20}' Honest=FALSE
echo "$(date +%H:%M:%S) NOTE lists/04_p2.sh finished" >> results.log
