#!/bin/bash
# C.1 B #16 #24 (latch, CoreV10Latch; + joint review v10 R10-M5), #17 (CoreV10Grad), #19 (CoreV10Stale), #22 (CoreV10Side),
# #23 (CoreV10Pin; + R10-L2).  Serial, <= 420 s each.
cd "$(dirname "$0")/.."; export TMO=420
# ---- #16 / #24 latch: F0 = 4 foundation seats ("24"), LN = 8 ("563"), RUN = 2 ("7"), cap max(1, ceil(n / 16))
L() { n=$1; inv=$2; pr=$3; shift 3; declare -A K=([F0]=4 [LN]=8 [RUN]=2 [HMAX]=6 [AMAX]=3 [CapOn]=TRUE [DIV]=16 [TMAX]=10 [AdvE]=FALSE
   [LatchMode]='"v10"' [InheritMode]='"both"' [PreConf]='"stop"' [ShrinkMay]=FALSE [OffMay]=TRUE [ReplMay]=TRUE)
  for kv in "$@"; do K[${kv%%=*}]="${kv#*=}"; done; a=(); for k in "${!K[@]}"; do a+=("$k = ${K[$k]}"); done
  ./gen10.sh CoreV10Latch "$n" "$inv" "$pr" "${a[@]}"; }
LI=TypeOK,InvLatchNeedsRun,InvPreLatchNoBlock,InvPostLatchDual,InvDualGateLatched,InvNoForged
L L10_latch_base       $LI InvLatchMonotone
L L10_latch_shrink     $LI InvLatchMonotone ShrinkMay=TRUE
L L10_latch_advE       TypeOK,InvLatchNeedsRun,InvPreLatchNoBlock,InvPostLatchDual,InvDualGateLatched InvLatchMonotone AdvE=TRUE
L L10_latch_run3       $LI InvLatchMonotone RUN=3 TMAX=11
MCEXTRA='PFill == InvFillSlow(4)
PLat == latched => w >= 6' L L10_24_fill_slow TypeOK,PFill,PLat ""
MCEXTRA='PLat == latched => w >= 6' L L10n_24_nocap TypeOK,PLat "" CapOn=FALSE
L L10p_latch_reachable ProbeNoLatch ""
L L10n_v9_from_genesis TypeOK,InvPreLatchNoBlock "" 'LatchMode="v9"'
L L10n_clearable       TypeOK "" InvLatchMonotone 'LatchMode="clear"'
L L10n_size_only       TypeOK,InvLatchNeedsRun "" 'LatchMode="size"'
L L10n_size_only_block ProbeNoBlockRightAfterLatch "" 'LatchMode="size"'
L L10o_run_block_after ProbeNoBlockRightAfterLatch ""
L L10n_inherit_drop    TypeOK "" InvLatchMonotone 'InheritMode="drop"'
# joint review v10 R10-M5 (a): before the latch adversary identities that reach the threshold by themselves stop the bridge
L L10x_R10M5a_prelatch_conflict_stop ProbeNoAdvStopPreLatch "" AMAX=9 HMAX=0 TMAX=10
L L10o_R10M5a_warn_only ProbeNoAdvStopPreLatch "" AMAX=9 HMAX=0 TMAX=10 'PreConf="warn"'
# R10-M5 (b): after the latch the universe shrinks; a few abstaining identities block every payout
L L10x_R10M5b_postlatch_small_block ProbeNoPostLatchBlockSmall "" ShrinkMay=TRUE
# ---- #17 graduation cross-check with grad_height as the segment end (N7-5)
ALL=TypeOK,InvGradNeedsRun,InvNoClockGrad,InvDepositPostGrad,InvNoRestart,InvBackstopDepositOnly,InvNoColdForNewShard,InvFlipNotBlockedByLaterBad
./gr10.sh Gr10r_base ${ALL%,InvFlipNotBlockedByLaterBad},InvGradCross InvGradMonotone
./gr10.sh Gr10_base  $ALL InvGradMonotone 'CrossMode="v10"'
./gr10.sh Gr10_newshard $ALL InvGradMonotone 'CrossMode="v10"' Elig=FALSE
./gr10.sh Gr10_cross_segment TypeOK,InvGradCross10,InvFlipNotBlockedByLaterBad "" 'CrossMode="v10"' TrackBad=TRUE
./gr10.sh Gr10n_v9cross_laterbad InvFlipNotBlockedByLaterBad ""
./gr10.sh Gr10n_v9cross_laterbad_newshard InvFlipNotBlockedByLaterBad "" Elig=FALSE
./gr10.sh Gr10n_nolastbad_forged TypeOK,InvGradCross10 "" 'CrossMode="nolastbad"' TrackBad=TRUE ForgePV=TRUE
./gr10.sh Gr10o_v10_forged_segment TypeOK,InvGradCross10 "" 'CrossMode="v10"' TrackBad=TRUE ForgePV=TRUE
./gr10.sh Gr10o_v10_forged_cleanG TypeOK,InvForgedFlipCleanG "" 'CrossMode="v10"' TrackBad=TRUE ForgePV=TRUE
./gr10.sh Gr10o_v9_forged_cleanG  TypeOK,InvForgedFlipCleanG "" TrackBad=TRUE ForgePV=TRUE
./gr10.sh Gr10p_grad ProbeNoGrad "" 'CrossMode="v10"'
# ---- #19 scheme C + D4-25
S() { n=$1; inv=$2; shift 2; declare -A K=([EXP]=3 [GRACE]=7 [EXITD]=35 [SETTTL]=30 [MAXAGE]=26 [VoidLag]=0 [TMAX]=90 [FreezeMode]='"exit"' [DeadMay]=TRUE)
  for kv in "$@"; do K[${kv%%=*}]="${kv#*=}"; done; a=(); for k in "${!K[@]}"; do a+=("$k = ${K[$k]}"); done
  ./gen10.sh CoreV10Stale "$n" "$inv" "" "${a[@]}"; }
SI=TypeOK,InvStaleExitReach,InvNoMutualWait,InvVoidNoFalseStale,InvNoExitWhileOK
S S10_stale_base $SI
S S10_stale_voidlag7 $SI VoidLag=7
S S10n_stale_voidlag8 TypeOK,InvVoidNoFalseStale VoidLag=8
S S10n_freeze_all TypeOK,InvNoMutualWait 'FreezeMode="all"'
MCEXTRA='PX == (hot = "dead" /\ leaf = "open" /\ now >= EXP + GRACE + EXITD - 1) => exitOK' S S10n_exit_one_day_earlier PX
# ---- #22 side tree
SD() { n=$1; inv=$2; shift 2; declare -A K=([Hon]='{"a", "b"}' [Tags]='{"K", "U"}' [AMAX]=1 [XLo]=0 [DecodeChk]=TRUE [AuditMode]='"window"' [KeyMode]='"window"' [MoveMay]=TRUE)
  for kv in "$@"; do K[${kv%%=*}]="${kv#*=}"; done; a=(); for k in "${!K[@]}"; do a+=("$k = ${K[$k]}"); done
  ./gen10.sh CoreV10Side "$n" "$inv" "" "${a[@]}"; }
SDI=TypeOK,InvSideTotal,InvSelfAuditCatches,InvKeyOneWindow
SD Sd10_side_base $SDI
SD Sd10_side_3acct_1tag $SDI 'Hon={"a", "b", "c"}' 'Tags={"K"}' AMAX=2
SD Sd10n_negative_amount TypeOK,InvSideTotal XLo=-1 DecodeChk=FALSE
SD Sd10n_audit_onchange TypeOK,InvSelfAuditCatches 'AuditMode="onchange"'
SD Sd10n_perm_keys TypeOK,InvKeyOneWindow 'KeyMode="perm"'
# ---- #23 beacon pin: 4 members, threshold 3; DUE 1, SHELVE 7, EXITMAX 5 (scaled 43 d), round 2 dealt at 9 / final at 10
P() { n=$1; inv=$2; shift 2; declare -A K=([NM]=4 [AdvM]='{1, 2}' [LostM]='{}' [DUE]=1 [SHELVE]=7 [EXITMAX]=5 [DEAL2]=9 [FIN2]=10 [TMAX]=12
   [ShelveMode]='"v28"' [ExitMode]='"v27"' [WithholdUse]='"weight"' [AdvMaj2]=FALSE)
  for kv in "$@"; do K[${kv%%=*}]="${kv#*=}"; done; a=(); for k in "${!K[@]}"; do a+=("$k = ${K[$k]}"); done
  ./gen10.sh CoreV10Pin "$n" "$inv" "" "${a[@]}"; }
PI=TypeOK,InvPinnedUnique,InvShelveBounded,InvRerollUnknown,InvWithholdNoSlash,InvPinExitBounded,InvHonestExitFree,InvWithholdComplete
P Pn10_pin_base $PI
P Pn10_pin_lost $PI 'LostM={3}' 'AdvM={1}'
P Pn10_pin_fin_early $PI DEAL2=2 FIN2=4
P Pn10_pin_fin_just_after $PI DEAL2=7 FIN2=8
P Pn10n_v27_no_shelve TypeOK,InvShelveBounded 'ShelveMode="none"'
P Pn10n_succ_final TypeOK,InvRerollUnknown 'ShelveMode="final"' DEAL2=2 FIN2=4
P Pn10n_v26_exit TypeOK,InvPinExitBounded 'ExitMode="v26"' 'ShelveMode="none"'
P Pn10n_slash TypeOK,InvWithholdNoSlash 'WithholdUse="slash"'
# R10-L2: dealing of the successor round closed before the abandon height, final after it; adversary majority in round 2
P Pn10x_R10L2_dealt_not_final InvRerollUnknown DEAL2=5 FIN2=8 AdvMaj2=TRUE 'AdvM={1, 2, 3}'
P Pn10o_R10L2_baseline TypeOK,InvRerollUnknown DEAL2=5 FIN2=8
echo "$(date +%H:%M:%S) NOTE lists/06_b.sh finished" >> results.log
