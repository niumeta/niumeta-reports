#!/bin/bash
# PRIORITY 1 (CRV freeze): appendix C.2 #22 (mixed quorum, wdCount), #23 (tolerant evaluation), #17 (small n, mechanism),
# #17 arithmetic with the strict m definition; also #24 (RESUME-1 hold) and #25 (RESUME-3 11 h) which use the same modules.
cd "$(dirname "$0")/.."; export TMO=900
g() { ./gen8.sh "$@"; }
# ---------- #17 arithmetic, strict m (2a < n) against the text (a < maj) ----------
CI=InvThresholds,InvPartition,InvHM,InvH,InvB,InvVoidable,InvOnceArith,InvM,InvStopVsAct,InvBrakeReach,InvBrakeReachM3
MCEXTRA='MC_NS == 7..128' g CoreV8Class2 K8t_text_7_128 InvVoidable "" "NS <- MC_NS" 'Mode = "bft"' 'MDef = "text"'
MCEXTRA='MC_NS == {n \in 7..128 : n % 2 = 1}' g CoreV8Class2 K8_text_odd_7_128 $CI "" "NS <- MC_NS" 'Mode = "bft"' 'MDef = "text"'
MCEXTRA='MC_NS == 7..128' g CoreV8Class2 K8_strict_7_128 $CI "" "NS <- MC_NS" 'Mode = "bft"' 'MDef = "strict"'
MCEXTRA='MC_NS == 21..385' g CoreV8Class2 K8_strict_21_385 $CI "" "NS <- MC_NS" 'Mode = "bft"' 'MDef = "strict"'
g CoreV8Class2 K8_strict_d1_129 $CI "" "NS = {129}" 'Mode = "d1"' 'MDef = "strict"'
# ---------- #23 / #22 message layer ----------
H3='{h1, h2, h3}'; A2='{a1, a2}'; H4='{h1, h2, h3, h4}'; A1='{a1}'; A3='{a1, a2, a3}'
B8=TypeOK,InvNoReplay,InvNoReplayV,InvNoRejoin,InvNoHarm,InvNoStaleVoid,InvNoHoard,InvBanned,InvQuorumV8
B7=TypeOK,InvNoReplay,InvNoReplayV,InvNoRejoin,InvNoHarm,InvNoStaleVoid,InvNoHoard,InvBanned,InvQuorum
# regression: v8 switches off = round-5 state counts (22 363 / 153 877)
./ws8.sh WS8r_v7_n5_s_count  "$H3" "$A2" 2 3 $B7,InvNoInval 3 2 1 FALSE 0 1 v7 CountInv=TRUE
./ws8.sh WS8r_v7_n7_t4_nolag "$H4" "$A3" 3 4 $B7 4 3 2 FALSE 0 1 v7
# negative controls
./ws8.sh WS8n_v7rule_advend_n5  "$H3" "$A2" 2 3 TypeOK,InvNoAdvEnd 4 3 2 FALSE 0 1 v7 TrackAdv=TRUE
./ws8.sh WS8n_v7rule_advend_n7  "$H4" "$A3" 3 4 TypeOK,InvNoAdvEnd 4 3 2 FALSE 0 1 v7 TrackAdv=TRUE
./ws8.sh WS8n_strict_left_tol   "$H3" "$A2" 2 3 TypeOK,InvTolerant 4 3 2 FALSE 0 1 v8 Tol=FALSE
./ws8.sh WS8n_strict_noleft_tol "$H3" "$A2" 2 3 TypeOK,InvTolerant 4 3 2 FALSE 0 1 v8 Tol=FALSE Leftover=FALSE
# the v8 text ("effective withdrawers must be non-empty") against the candidate ("an empty W is skipped when V is given")
./ws8.sh WS8t_text_tol_n5       "$H3" "$A2" 2 3 TypeOK,InvTolerant 4 3 2 FALSE 0 1 v8
./ws8.sh WS8t_text_noleft_tol_n5 "$H3" "$A2" 2 3 TypeOK,InvTolerant 4 3 2 FALSE 0 1 v8 Leftover=FALSE
./ws8.sh WS8_n5_s_nolag   "$H3" "$A2" 2 3 $B8,InvTolerant,InvNoAdvEnd,InvNoInval 3 2 1 FALSE 0 1 v8s TrackAdv=TRUE CountInv=TRUE
./ws8.sh WS8_n5_t4        "$H3" "$A2" 2 3 $B8,InvTolerant,InvNoAdvEnd 4 3 2 TRUE 0 1 v8s TrackAdv=TRUE
./ws8.sh WS8_n5_t4_nolag  "$H3" "$A2" 2 3 $B8,InvTolerant,InvNoAdvEnd,InvNoInval 4 3 2 FALSE 0 1 v8s TrackAdv=TRUE CountInv=TRUE
./ws8.sh WS8_n5_h_t4      "$H4" "$A1" 2 3 $B8,InvTolerant,InvNoAdvEnd 4 3 2 FALSE 0 1 v8s TrackAdv=TRUE
./ws8.sh WS8_n5_t4_text   "$H3" "$A2" 2 3 $B8,InvNoAdvEnd,InvNoInval 4 3 2 FALSE 0 1 v8 TrackAdv=TRUE CountInv=TRUE
./ws8.sh WS8o_n5_advendlit "$H3" "$A2" 2 3 TypeOK,InvNoAdvEndLit 4 3 2 FALSE 0 1 v8s TrackAdv=TRUE
./ws8.sh WS8_n5_t5_nolag  "$H3" "$A2" 2 3 $B8,InvTolerant,InvNoAdvEnd 5 3 2 FALSE 0 1 v8s TrackAdv=TRUE
./ws8.sh WS8_n7_t4_nolag  "$H4" "$A3" 3 4 $B8,InvTolerant,InvNoAdvEnd 4 3 2 FALSE 0 1 v8s TrackAdv=TRUE
# veto cell (voidVeto, same shape): one-shot instance, no expiry, binding (h, c, k, pkRoot, cell.since)
./ws8.sh VS8_n5_t4        "$H3" "$A2" 2 3 $B8,InvTolerant,InvNoAdvEnd 4 99 2 FALSE 0 1 v8s TrackAdv=TRUE MaxInst=1 ISSUE_W=99 'BindWd="since"' 'BindVoid="since"'
./ws8.sh VS8n_v7rule_advend "$H3" "$A2" 2 3 TypeOK,InvNoAdvEnd 4 99 2 FALSE 0 1 v7 TrackAdv=TRUE MaxInst=1 ISSUE_W=99 'BindWd="since"' 'BindVoid="since"'
# ---------- #24 RESUME-1 hold (void window 1 tick; a false reading lasts at most CondFalseMax ticks) ----------
./ws8.sh WS8h_nohold_blip1 "$H3" "$A2" 2 3 TypeOK,InvNoStaleVoid 5 5 2 TRUE 1 1 v8s CondFalseMax=1
./ws8.sh WS8h_hold2_blip1  "$H3" "$A2" 2 3 TypeOK,InvNoStaleVoid 5 5 2 TRUE 1 1 v8s Hold=2 CondFalseMax=1
./ws8.sh WS8h_hold2_blip2  "$H3" "$A2" 2 3 TypeOK,InvNoStaleVoid 5 5 2 TRUE 1 1 v8s Hold=2 CondFalseMax=2
./ws8.sh WS8h_hold2_blip3  "$H3" "$A2" 2 3 TypeOK,InvNoStaleVoid 6 6 2 TRUE 1 1 v8s Hold=2 CondFalseMax=3
./ws8.sh WS8h_hold1_blip1  "$H3" "$A2" 2 3 TypeOK,InvNoStaleVoid 5 5 2 TRUE 1 1 v8s Hold=1 CondFalseMax=1
./ws8.sh WS8h_hold1_blip2  "$H3" "$A2" 2 3 TypeOK,InvNoStaleVoid 5 5 2 TRUE 1 1 v8s Hold=1 CondFalseMax=2
./ws8.sh WS8h_hold2_free_w0 "$H3" "$A2" 2 3 TypeOK,InvNoStaleVoid,InvNoReplay,InvNoReplayV,InvNoHarm 5 5 2 TRUE 0 1 v8s Hold=2
echo "$(date +%H:%M:%S) NOTE lists/02_p1.sh finished" >> results.log
