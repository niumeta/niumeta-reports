#!/bin/bash
# corrections to lists/06 (latch): (1) the latch needs n >= LN (4 windows at +1 per window from 4) and RUN = 2 qualified
# entries, the first of which is the window in which n reaches LN: earliest latch = window 5 (lists/06 asked for 6);
# (2) L10n_clearable / L10n_inherit_drop were called with the property in the wrong argument position (not checked).
cd "$(dirname "$0")/.."; export TMO=420
L() { n=$1; inv=$2; pr=$3; shift 3; declare -A K=([F0]=4 [LN]=8 [RUN]=2 [HMAX]=6 [AMAX]=3 [CapOn]=TRUE [DIV]=16 [TMAX]=10 [AdvE]=FALSE
   [LatchMode]='"v10"' [InheritMode]='"both"' [PreConf]='"stop"' [ShrinkMay]=FALSE [OffMay]=TRUE [ReplMay]=TRUE)
  for kv in "$@"; do K[${kv%%=*}]="${kv#*=}"; done; a=(); for k in "${!K[@]}"; do a+=("$k = ${K[$k]}"); done
  ./gen10.sh CoreV10Latch "$n" "$inv" "$pr" "${a[@]}"; }
MCEXTRA='PFill == InvFillSlow(4)
PLat == latched => w >= 5' L L10_24b_fill_slow TypeOK,PFill,PLat ""
MCEXTRA='PLat == latched => w >= 6' L L10n_24b_one_earlier TypeOK,PLat ""
MCEXTRA='PFill == InvFillSlow(4)' L L10n_24b_nocap_fill TypeOK,PFill "" CapOn=FALSE
L L10n_b_clearable    TypeOK InvLatchMonotone 'LatchMode="clear"'
L L10n_b_inherit_drop TypeOK InvLatchMonotone 'InheritMode="drop"'
MCEXTRA='ProbeNoBlockAfterLatch == ~(latched /\ blk /\ N >= LN)' L L10o_b_block_after_latch ProbeNoBlockAfterLatch ""
# #17 again: (a) the segment property exhaustively on a smaller instance (Gr10_cross_segment of lists/06 is bounded);
# (b) with a FORGED graduation bit: "no flip while an installed unqualified window lies inside the claimed segment"
#     (InvGradCrossSeg; ghost segFlip added to CoreV10Grad after lists/06)
./gr10.sh Gr10_cross_segment_s TypeOK,InvGradCross10,InvGradCrossSeg,InvFlipNotBlockedByLaterBad "" 'CrossMode="v10"' TrackBad=TRUE TMAX=11 SUNE=10 'NSet={9, 262}'
./gr10.sh Gr10n_nolastbad_forged_seg TypeOK,InvGradCrossSeg "" 'CrossMode="nolastbad"' TrackBad=TRUE ForgePV=TRUE
./gr10.sh Gr10o_v10_forged_seg TypeOK,InvGradCrossSeg "" 'CrossMode="v10"' TrackBad=TRUE ForgePV=TRUE
./gr10.sh Gr10o_v9_forged_cleanG_s TypeOK,InvForgedFlipCleanG "" TrackBad=TRUE ForgePV=TRUE TMAX=10 SUNE=9 BACK=8 'NSet={9, 262}'
# #22 reduced side-tree instances (the two positive runs of lists/06 were far too large)
SD() { n=$1; inv=$2; shift 2; declare -A K=([Hon]='{"a", "b"}' [Tags]='{"K"}' [AMAX]=1 [XNeg]=FALSE [DecodeChk]=TRUE [AuditMode]='"window"' [KeyMode]='"window"' [MoveMay]=TRUE)
  for kv in "$@"; do K[${kv%%=*}]="${kv#*=}"; done; a=(); for k in "${!K[@]}"; do a+=("$k = ${K[$k]}"); done
  ./gen10.sh CoreV10Side "$n" "$inv" "" "${a[@]}"; }
SDI=TypeOK,InvSideTotal,InvSelfAuditCatches,InvKeyOneWindow
SD Sd10b_2hon_1tag $SDI
SD Sd10b_1hon_2tags $SDI 'Hon={"a"}' 'Tags={"K", "U"}'
SD Sd10b_3hon_1tag $SDI 'Hon={"a", "b", "c"}' MoveMay=FALSE
SD Sd10b_2hon_1tag_amax2 $SDI AMAX=2 MoveMay=FALSE
SD Sd10nb_negative_amount TypeOK,InvSideTotal XNeg=TRUE DecodeChk=FALSE
SD Sd10nb_audit_onchange TypeOK,InvSelfAuditCatches 'AuditMode="onchange"'
# R10-H1 (b) with a bound far beyond "2 d maturity + 21 d lock": the shortest counterexample of D10x_R10H1b_isolated_e9
# (DEVB 24) is only a proposal delayed by 4 days; DEVB = 45 asks for a P-ii that cannot get in for about three weeks
C="SunH=14 SunE=14 Cap129=TRUE D2Closed=FALSE"; NODEADP='V10={"sp", "ord", "disp", "xsel", "d2w", "pii"}'
./d1x.sh D10x_R10H1b_isolated_e9_devb45 TypeOK,InvDevReach "" $C 'FN={129}' "$NODEADP" 'ELEN={9}' DEVB=45 TMAX=98
MCEXTRA='PNeverProp == ~(devT0 >= 0 /\ now >= devT0 + 60 /\ slot.kind = "none")' ./d1x.sh D10x_R10H1b_isolated_e9_never PNeverProp "" $C 'FN={129}' "$NODEADP" 'ELEN={9}' TMAX=105
./d1x.sh D10_4_dev_e7_isolated_devb45 TypeOK,InvDevReach "" $C 'FN={129}' "$NODEADP" DEVB=45 TMAX=98
# where does the 0 - 1 % difference of GENERATED states between CoreV9D1Auth and CoreV10D1Auth (V10 = {}) come from?  (coverage)
EXTRA="-coverage 1" ./d1v9.sh D10v3_cov_text_coop_fast TypeOK,InvRecoverFast,InvRecoverReach "" SunH=14 SunE=14 TMAX=84 Coop=TRUE
EXTRA="-coverage 1" ./d1x.sh  D10r3_cov_text_coop_fast TypeOK,InvRecoverFast,InvRecoverReach "" SunH=14 SunE=14 TMAX=84 Coop=TRUE
echo "$(date +%H:%M:%S) NOTE lists/09_b_follow.sh finished" >> results.log
