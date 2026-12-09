#!/bin/bash
# C.1 #2 - #4: concrete bitmaps + signed messages (CoreV6WdSet, reduced module).  N = 5: 3 honest + 2 attacker seats (m epoch; T_stop 2,
# majority 3) or 4 + 1 (h epoch).  "s" runs: TMAX 3, STOP_TTL 2, STOP_GRACE 1 (meant to be exhausted); "t4" runs: TMAX 4, TTL 3, GRACE 2 (capped)
cd "$(dirname "$0")/.."
export TMO=${TMO:-240} LANE=small FORCE=1
INV=TypeOK,InvNoReplay,InvNoRejoin,InvBanned,InvQuorum
H3='{h1, h2, h3}'; A2='{a1, a2}'; H4='{h1, h2, h3, h4}'; A1='{a1}'
# negative controls and violation probes (stop at the first violation)
./ws8.sh WS_v6_n5_voidreplay "$H3" "$A2" 2 3 TRUE since hash TypeOK,InvNoReplayV 4 3 2 TRUE
./ws8.sh WS_noban_since_n5 "$H3" "$A2" 2 3 FALSE since hash TypeOK,InvNoRejoin 4 3 2 TRUE
./ws8.sh WS_noban_since_n5_replay "$H3" "$A2" 2 3 FALSE since hash TypeOK,InvNoReplay 4 3 2 TRUE
./ws8.sh WS_noban_since_n5_harm "$H3" "$A2" 2 3 FALSE since hash TypeOK,InvNoHarm 4 3 2 TRUE
./ws8.sh WS_since_since_n5_nolag "$H3" "$A2" 2 3 TRUE since since TypeOK,InvNoReplayV 4 3 2 FALSE
./ws8.sh WS_since_since_n5_nolag_harm "$H3" "$A2" 2 3 TRUE since since TypeOK,InvNoHarm 4 3 2 FALSE
# v6 text (withdraw: (k, stopSince); void: stopSetHash; withdrawers banned)
./ws8.sh WS_v6_n5_s "$H3" "$A2" 2 3 TRUE since hash $INV 3 2 1 TRUE
./ws8.sh WS_v6_n5_s_nolag "$H3" "$A2" 2 3 TRUE since hash $INV 3 2 1 FALSE
./ws8.sh WS_v6_n5_s_voidharm "$H3" "$A2" 2 3 TRUE since hash TypeOK,InvNoHarm 3 2 1 TRUE
./ws8.sh WS_v6_n5_h_s "$H4" "$A1" 2 3 TRUE since hash $INV 3 2 1 TRUE
# candidate: both messages bound to the stored instance counter
./ws8.sh WS_seq_seq_n5_s "$H3" "$A2" 2 3 TRUE seq seq $INV,InvNoReplayV,InvNoHarm 3 2 1 TRUE
./ws8.sh WS_seq_seq_n5_s_nolag "$H3" "$A2" 2 3 TRUE seq seq $INV,InvNoReplayV,InvNoHarm 3 2 1 FALSE
# void bound to (k, stopSince) with honest seats acting on confirmed state
./ws8.sh WS_since_since_n5_s "$H3" "$A2" 2 3 TRUE since since $INV,InvNoReplayV,InvNoHarm 3 2 1 TRUE
# observation: withdraw bound to stopSetHash (v5); counters on
./ws8.sh WS_hash_hash_n5_s "$H3" "$A2" 2 3 TRUE hash hash $INV 3 2 1 TRUE TRUE
# longer horizon, capped (bounded results)
./ws8.sh WS_v6_n5_t4 "$H3" "$A2" 2 3 TRUE since hash $INV 4 3 2 TRUE
./ws8.sh WS_seq_seq_n5_t4_nolag "$H3" "$A2" 2 3 TRUE seq seq $INV,InvNoReplayV,InvNoHarm 4 3 2 FALSE
