#!/bin/bash
# C.1 #1 #2 #4 and C.2 #7: message layer (CoreV7WdSet).  N = 5: 3 honest + 2 attacker seats (m epoch; T_stop 2, majority 3)
# or 4 + 1 (h epoch); N = 7: 4 + 3 (T_stop 3, majority 4).  "s": TMAX 3, TTL 2, GRACE 1; "t4": TMAX 4, TTL 3, GRACE 2.
# ws.sh <name> Hon Adv T MAJ BindWd BindVoid invs TMAX TTL GRACE SignLag VoidW WdW Atomic [CondHold VoidAtStart CountInv MaxInst ISSUE_W Ban]
cd "$(dirname "$0")/.."; export FORCE=1
H3='{h1, h2, h3}'; A2='{a1, a2}'; H4='{h1, h2, h3, h4}'; A1='{a1}'; A3='{a1, a2, a3}'
INV=TypeOK,InvNoReplay,InvNoReplayV,InvNoRejoin,InvNoHarm,InvNoStaleVoid,InvNoHoard,InvBanned,InvQuorum
export TMO=300
# ---- negative controls first (each stops at its first violation) ----
./ws.sh WS7n_v6text_voidreplay "$H3" "$A2" 2 3 since hash TypeOK,InvNoReplayV 4 3 2 TRUE 99 99 FALSE
./ws.sh WS7n_v6text_voidharm   "$H3" "$A2" 2 3 since hash TypeOK,InvNoHarm 3 2 1 TRUE 99 99 FALSE
./ws.sh WS7n_hashvoid_replay   "$H3" "$A2" 2 3 seq hash TypeOK,InvNoReplayV 4 3 2 TRUE 99 1 TRUE
./ws.sh WS7n_hashvoid_harm     "$H3" "$A2" 2 3 seq hash TypeOK,InvNoHarm 4 3 2 TRUE 99 1 TRUE
./ws.sh WS7n_hashvoid_w0_replay "$H3" "$A2" 2 3 seq hash TypeOK,InvNoReplayV,InvNoHarm 4 3 2 FALSE 0 1 TRUE
./ws.sh WS7n_sincevoid_nolag_replay "$H3" "$A2" 2 3 seq since TypeOK,InvNoReplayV 4 3 2 FALSE 99 1 TRUE
./ws.sh WS7n_sincevoid_nolag_harm   "$H3" "$A2" 2 3 seq since TypeOK,InvNoHarm 4 3 2 FALSE 99 1 TRUE
./ws.sh WS7n_sincevoid_nolag_w0     "$H3" "$A2" 2 3 seq since TypeOK,InvNoReplayV,InvNoHarm 4 3 2 FALSE 0 1 TRUE
./ws.sh WS7n_novoidwin_stalevoid "$H3" "$A2" 2 3 seq seq TypeOK,InvNoStaleVoid 4 3 2 TRUE 99 1 TRUE
./ws.sh WS7n_nowdwin_hoard       "$H3" "$A2" 2 3 seq seq TypeOK,InvNoHoard 4 3 2 TRUE 0 99 TRUE
./ws.sh WS7n_noban_rejoin        "$H3" "$A2" 2 3 seq seq TypeOK,InvNoRejoin 4 3 2 TRUE 0 1 TRUE 1 FALSE FALSE 2 1 FALSE
./ws.sh WS7n_noban_replay        "$H3" "$A2" 2 3 seq seq TypeOK,InvNoReplay 4 3 2 TRUE 0 1 TRUE 1 FALSE FALSE 2 1 FALSE
./ws.sh WS7n_hash_count          "$H3" "$A2" 2 3 hash hash TypeOK,InvNoInval 3 2 1 TRUE 99 99 FALSE 1 FALSE TRUE
# ---- v7 rules ----
./ws.sh WS7_n5_s        "$H3" "$A2" 2 3 seq seq $INV 3 2 1 TRUE 0 1 TRUE
./ws.sh WS7_n5_s_nolag  "$H3" "$A2" 2 3 seq seq $INV 3 2 1 FALSE 0 1 TRUE
./ws.sh WS7_n5_s_count  "$H3" "$A2" 2 3 seq seq $INV,InvNoInval 3 2 1 FALSE 0 1 TRUE 1 FALSE TRUE
./ws.sh WS7_n5_h_s      "$H4" "$A1" 2 3 seq seq $INV 3 2 1 FALSE 0 1 TRUE
export TMO=900
./ws.sh WS7_n5_t4       "$H3" "$A2" 2 3 seq seq $INV 4 3 2 TRUE 0 1 TRUE
./ws.sh WS7_n5_t4_nolag "$H3" "$A2" 2 3 seq seq $INV 4 3 2 FALSE 0 1 TRUE
./ws.sh WS7_n5_h_t4     "$H4" "$A1" 2 3 seq seq $INV 4 3 2 FALSE 0 1 TRUE
./ws.sh WS7_n5_t4_count "$H3" "$A2" 2 3 seq seq TypeOK,InvNoInval 4 3 2 FALSE 0 1 TRUE 1 FALSE TRUE
# ---- observation: the 1 d withdraw window (an honest signer removed after the reason came back) ----
export TMO=300
./ws.sh WS7o_stalewd_w1 "$H3" "$A2" 2 3 seq seq TypeOK,InvNoStaleWd 4 3 2 TRUE 0 1 TRUE
./ws.sh WS7o_stalewd_w0 "$H3" "$A2" 2 3 seq seq TypeOK,InvNoStaleWd 3 2 1 TRUE 0 0 TRUE
# ---- C.1 #2: void window (ticks) against the minimum length of a false period (CondHold), with / without "sign at start" ----
export TMO=600
for h in 1 2 3; do for w in 0 1 2; do for vs in FALSE TRUE; do
  ./ws.sh WS7w_hold${h}_w${w}_start$vs "$H3" "$A2" 2 3 seq seq TypeOK,InvNoStaleVoid 5 5 2 TRUE $w 1 TRUE $h $vs
done; done; done
# ---- C.2 #7: veto cell = one-shot instance, no expiry, veto message without issuedAt, binding (h, c, k, cell.since) ----
export TMO=600
VINV=TypeOK,InvNoReplay,InvNoReplayV,InvNoRejoin,InvNoHarm,InvNoStaleVoid,InvNoHoard,InvBanned,InvQuorum
./ws.sh VS7n_hash_count  "$H3" "$A2" 2 3 hash hash TypeOK,InvNoInval 3 99 1 FALSE 0 1 TRUE 1 FALSE TRUE 1 99
./ws.sh VS7n_noissuedat  "$H3" "$A2" 2 3 since since TypeOK,InvNoStaleVoid 4 99 2 FALSE 99 1 TRUE 1 FALSE FALSE 1 99
./ws.sh VS7n_since_twoshot_nolag "$H3" "$A2" 2 3 since since TypeOK,InvNoReplayV,InvNoReplay 4 3 2 FALSE 99 99 TRUE 1 FALSE FALSE 2 1
./ws.sh VS7_n5_s         "$H3" "$A2" 2 3 since since $VINV,InvNoInval 3 99 1 FALSE 0 1 TRUE 1 FALSE TRUE 1 99
./ws.sh VS7_n5_t4        "$H3" "$A2" 2 3 since since $VINV 4 99 2 FALSE 0 1 TRUE 1 FALSE FALSE 1 99
./ws.sh VS7_n5_h_t4      "$H4" "$A1" 2 3 since since $VINV 4 99 2 FALSE 0 1 TRUE 1 FALSE FALSE 1 99
# ---- larger, capped (bounded if not finished) ----
export TMO=1200
./ws.sh WS7_n5_t5_nolag "$H3" "$A2" 2 3 seq seq $INV 5 3 2 FALSE 0 1 TRUE
./ws.sh WS7_n7_t4_nolag "$H4" "$A3" 3 4 seq seq $INV 4 3 2 FALSE 0 1 TRUE
./ws.sh VS7_n7_t4       "$H4" "$A3" 3 4 since since $VINV 4 99 2 FALSE 0 1 TRUE 1 FALSE FALSE 1 99
echo "$(date +%H:%M:%S) NOTE lists/01_ws.sh finished" >> results.log
