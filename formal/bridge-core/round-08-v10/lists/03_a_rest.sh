#!/bin/bash
# C.1 A #5 (vo capacity, CoreV10VetoCap), #9 (ADD, CoreV10Add), #8 (STOP_JOIN union threshold, CoreV10WdSet2).  Serial.
cd "$(dirname "$0")/.."; export TMO=900
# ---- #9 ADD(s)
A() { ./gen10.sh CoreV10Add "$1" TypeOK "$2" "MAXS = $3" "NewN = {10, 129}" "EndMay = $4" "AddPre = \"$5\"" "TwoStep = $6" "FallMay = $7"; }
A A10n_v9_add_after_end   AddKeepsGov 2 TRUE none FALSE FALSE
A A10n_v9_add_after_end_3 AddKeepsGov 3 TRUE none FALSE FALSE
A A10r_v9_add_in_window   AddKeepsGov 3 FALSE none FALSE FALSE
A A10_add_after_end   AddKeepsGov,AddNewHasAuth 2 TRUE v10 FALSE FALSE
A A10_add_after_end_3 AddKeepsGov,AddNewHasAuth 3 TRUE v10 FALSE FALSE
A A10_add_twostep_3   AddKeepsGov,AddNewHasAuth 3 TRUE v10 TRUE FALSE
A A10_add_twostep_fall_4 AddKeepsGov,AddNewHasAuth 4 TRUE v10 TRUE TRUE
A A10n_add_prop_only  AddNewHasAuth 3 TRUE prop TRUE FALSE
A A10n_add_prop_only_gov AddKeepsGov 3 TRUE prop TRUE FALSE
# ---- #5 vo capacity lemma: RecNewer is the rule; the written record is chosen at execution (final: age 2..25)
VC() { n=$1; inv=$2; shift 2; ./gen10.sh CoreV10VetoCap "$n" "$inv" "" "Slots = 9" "VoSlots = 5" "MaxProofLag = 26" "ReanchorAt = 47" "VIM = 26" "AgedIss = 47" "VCM = 1" "WithStops = TRUE" "WithVetoes = FALSE" "$@"; }
VC C10r_vo5_lag26_re47    InvVo "RecoverOn = FALSE" "RecLo = 23" "RecHi = 25" "RecNewer = FALSE" "DevOn = FALSE" "DevNewer = FALSE"
VC C10r_vo5_recover2_newer InvVo "RecoverOn = TRUE" "RecLo = 23" "RecHi = 25" "RecNewer = TRUE" "DevOn = FALSE" "DevNewer = FALSE"
VC C10n_vo5_recover2      InvVo "RecoverOn = TRUE" "RecLo = 23" "RecHi = 25" "RecNewer = FALSE" "DevOn = FALSE" "DevNewer = FALSE"
VC C10n_vo5_xsel_norecheck InvVo "RecoverOn = TRUE" "RecLo = 2" "RecHi = 25" "RecNewer = FALSE" "DevOn = FALSE" "DevNewer = FALSE"
TMO=1800 VC C10_vo5_xsel  InvVo,TrackVo "RecoverOn = TRUE" "RecLo = 2" "RecHi = 25" "RecNewer = TRUE" "DevOn = FALSE" "DevNewer = FALSE"
# I-67 last clause: the lemma under ALL three kinds of re-anchor (P-ii writes the matured head, not required to be newer)
TMO=1800 VC C10_vo5_dev   InvVo,TrackVo "RecoverOn = TRUE" "RecLo = 2" "RecHi = 25" "RecNewer = TRUE" "DevOn = TRUE" "DevNewer = FALSE"
# ---- #8 STOP_JOIN: regression of the module with JoinRule = "v9" (CoreV9WdSet2: 186 880 / 98 049 / 72 411)
H3='{h1, h2, h3}'; A2='{a1, a2}'; H4='{h1, h2, h3, h4}'; A3='{a1, a2, a3}'
B9=TypeOK,InvNoReplay,InvNoReplayV,InvNoRejoin,InvNoHarm,InvNoStaleVoid,InvNoHoard,InvBanned,InvQuorumV8,InvTolerant,InvNoAdvEnd,InvJoinBound
P2=InvNoStaleVoid,InvNoHarm,InvNoReplay,InvNoReplayV,InvJoinBound,InvRelease,InvNoStaleAlpha
W() { n="$1"; inv="$2"; tmax="$3"; shift 3; ./ws10.sh "$n" "$H3" "$A2" 2 3 "TypeOK,$inv" "$tmax" 5 2 TRUE 1 1 v9 ISSUE_W=2 "$@"; }
J='JoinRule="v10"'
./ws10.sh WS10r_i49_lit_n5b "$H3" "$A2" 2 3 $B9 5 3 2 FALSE 0 1 v9 TrackAdv=TRUE InSetJoin=FALSE
W WS10r_lit_h2_b2 $P2 6 Hold=2 CondFalseMax=2 InSetJoin=FALSE
W WS10r_h2_b2     $P2 6 Hold=2 CondFalseMax=2
# positive, v10 contract (literal node reading: seats inside the instance do not sign STOP_JOIN), with / without a late seat
W WS10_M2_latejoin_q InvJoinReach10,InvNewNotStrandedQ,InvNoMinorityExtend 5 Hold=2 CondFalseMax=2 InSetJoin=FALSE 'Late={h3}' "$J"
W WS10_M2_stranded_q InvJoinReach10,InvNewNotStrandedQ,InvNoMinorityExtend 5 Hold=2 CondFalseMax=2 InSetJoin=FALSE "$J"
./ws10.sh WS10_i49_lit_n5  "$H3" "$A2" 2 3 $B9,InvNoMinorityExtend,InvJoinReach10 5 3 2 FALSE 0 1 v9 TrackAdv=TRUE InSetJoin=FALSE 'Late={h3}' "$J"
./ws10.sh WS10_i49_lit_n5b "$H3" "$A2" 2 3 $B9,InvNoMinorityExtend,InvJoinReach10 5 3 2 FALSE 0 1 v9 TrackAdv=TRUE InSetJoin=FALSE "$J"
./ws10.sh WS10_i49_n5_t5   "$H3" "$A2" 2 3 $B9,InvNoMinorityExtend 5 3 2 FALSE 0 1 v9 TrackAdv=TRUE "$J"
W WS10h_lit_h1_b1      $P2,InvNoMinorityExtend 6 Hold=1 CondFalseMax=1 InSetJoin=FALSE "$J"
W WS10h_lit_h2_b2      $P2,InvNoMinorityExtend 6 Hold=2 CondFalseMax=2 InSetJoin=FALSE "$J"
W WS10h_lit_late_h2_b2 $P2,InvNoMinorityExtend 6 Hold=2 CondFalseMax=2 InSetJoin=FALSE 'Late={h3}' "$J"
W WS10h_h2_b2          $P2,InvNoMinorityExtend 6 Hold=2 CondFalseMax=2 "$J"
W WS10g_lit_h2_b3      InvNoStaleVoid 7 Hold=2 CondFalseMax=3 InSetJoin=FALSE "$J"
W WS10a_lit_h2_free    InvJoinBound,InvRelease,InvNoStaleAlpha,InvNoReplay,InvNoReplayV,InvNoMinorityExtend 6 Hold=2 InSetJoin=FALSE "$J"
W WS10a_lit_late_h2_free InvJoinBound,InvRelease,InvNoStaleAlpha,InvNoReplay,InvNoReplayV,InvNoMinorityExtend 6 Hold=2 InSetJoin=FALSE 'Late={h3}' "$J"
# negative controls
W WS10n_v9join_latejoin_q InvJoinReach10 5 Hold=2 CondFalseMax=2 InSetJoin=FALSE 'Late={h3}'
W WS10n_ext_minority      InvNoMinorityExtend 5 Hold=2 CondFalseMax=2 InSetJoin=FALSE 'Late={h3}' 'JoinRule="v10ext"'
W WS10n_noR7_stranded     InvNewNotStrandedQ 5 Hold=2 CondFalseMax=2 InSetJoin=FALSE "$J" R7=FALSE
W WS10n_lit_noR5_h2_b2    InvNoStaleVoid 6 Hold=2 CondFalseMax=2 InSetJoin=FALSE 'R5="none"' "$J"
./ws10.sh WS10n_emptyrevert_n5 "$H3" "$A2" 2 3 TypeOK,InvTolerant 4 3 2 FALSE 0 1 v9 'EmptyWd="revert"' "$J"
# N = 7 (T_stop 3, majority 4)
TMO=1800 ./ws10.sh WS10_lit_n7_t4_nolag "$H4" "$A3" 3 4 $B9,InvNoMinorityExtend,InvJoinReach10T 4 3 2 FALSE 0 1 v9 TrackAdv=TRUE InSetJoin=FALSE "$J"
TMO=1800 ./ws10.sh WS10_lit_n7_late_t4 "$H4" "$A3" 3 4 $B9,InvNoMinorityExtend,InvJoinReach10T 4 3 2 FALSE 0 1 v9 TrackAdv=TRUE InSetJoin=FALSE 'Late={h4}' "$J"
# observation: can a late seat always join an instance that continues BELOW the threshold (i')?  (T_stop 3 and an artificial 4)
./ws10.sh WS10o_join_below_n7 "$H4" "$A3" 3 4 TypeOK,InvJoinReach10 4 3 2 FALSE 0 1 v9 InSetJoin=FALSE 'Late={h4}' "$J"
./ws10.sh WS10o_join_below_T4 "$H4" "$A3" 4 4 TypeOK,InvJoinReach10 4 3 2 FALSE 0 1 v9 InSetJoin=FALSE 'Late={h4}' "$J"
echo "$(date +%H:%M:%S) NOTE lists/03_a_rest.sh finished" >> results.log
