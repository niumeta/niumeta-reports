#!/bin/bash
# C.1 #2 - #4: concrete bitmaps + signed messages (CoreV6WdSet), small N; seats are model values, symmetric per role
# ws6.sh <name> <Hon> <Adv> <T> <MAJ> <Ban> <BindWd> <BindVoid> [invs] [TMAX] [MaxInst] [SignLag]
cd "$(dirname "$0")/.."
INV=TypeOK,InvNoReplay,InvNoRejoin,InvBanned,InvQuorum
export TMO=${TMO:-360} LANE=small FORCE=1
H3='{h1, h2, h3}'; A2='{a1, a2}'; H4='{h1, h2, h3, h4}'; A1='{a1}'; A3='{a1, a2, a3}'
# v6 text: withdraw bound to (k, stopSince), void bound to stopSetHash, withdrawers banned.  N = 5 (T 2, maj 3), A = 2 (m epoch) / 1 (h epoch)
./ws7.sh WS_v6_n5_t4 "$H3" "$A2" 2 3 TRUE since hash $INV 4 2
./ws7.sh WS_v6_n5_h_t4 "$H4" "$A1" 2 3 TRUE since hash $INV 4 2
./ws7.sh WS_v6_n5_t4_nolag "$H3" "$A2" 2 3 TRUE since hash $INV 4 2 FALSE
./ws7.sh WS_v6_n5_voidreplay "$H3" "$A2" 2 3 TRUE since hash TypeOK,InvNoReplayV 4 2
./ws7.sh WS_v6_n5_voidharm "$H3" "$A2" 2 3 TRUE since hash TypeOK,InvNoHarm 4 2
./ws7.sh WS_v6_n5_h_voidharm "$H4" "$A1" 2 3 TRUE since hash TypeOK,InvNoHarm 4 2
# negative control: withdrawal does not ban (C.1 #2, #3)
./ws7.sh WS_noban_since_n5 "$H3" "$A2" 2 3 FALSE since hash TypeOK,InvNoRejoin 4 2
./ws7.sh WS_noban_since_n5_replay "$H3" "$A2" 2 3 FALSE since hash TypeOK,InvNoReplay 4 2
./ws7.sh WS_noban_since_n5_harm "$H3" "$A2" 2 3 FALSE since hash TypeOK,InvNoHarm 4 2
# observation: withdraw bound to stopSetHash (v5): batches invalidate each other (NEWSELFINVAL), joins invalidate (NEWINVAL)
./ws7.sh WS_hash_hash_n5_t4 "$H3" "$A2" 2 3 TRUE hash hash $INV 4 2 TRUE TRUE
./ws7.sh WS_v6_n5_t4_count "$H3" "$A2" 2 3 TRUE since hash $INV 4 2 TRUE TRUE
# alternatives for the void branch: (k, stopSince) and a stored instance counter
./ws7.sh WS_since_since_n5_t4 "$H3" "$A2" 2 3 TRUE since since $INV,InvNoReplayV,InvNoHarm 4 2
./ws7.sh WS_since_since_n5_nolag "$H3" "$A2" 2 3 TRUE since since TypeOK,InvNoReplayV 4 2 FALSE
./ws7.sh WS_since_since_n5_nolag_harm "$H3" "$A2" 2 3 TRUE since since TypeOK,InvNoHarm 4 2 FALSE
./ws7.sh WS_seq_seq_n5_t4 "$H3" "$A2" 2 3 TRUE seq seq $INV,InvNoReplayV,InvNoHarm 4 2
./ws7.sh WS_seq_seq_n5_t4_nolag "$H3" "$A2" 2 3 TRUE seq seq $INV,InvNoReplayV,InvNoHarm 4 2 FALSE
./ws7.sh WS_seq_seq_n5_h_t4_nolag "$H4" "$A1" 2 3 TRUE seq seq $INV,InvNoReplayV,InvNoHarm 4 2 FALSE
# longer horizon (5 ticks) for the two main variants
./ws7.sh WS_v6_n5_t5 "$H3" "$A2" 2 3 TRUE since hash $INV 5 2
./ws7.sh WS_seq_seq_n5_t5 "$H3" "$A2" 2 3 TRUE seq seq $INV,InvNoReplayV,InvNoHarm 5 2
# N = 7 (T 3, maj 4), A = 3
./ws7.sh WS_v6_n7_t4 "$H4" "$A3" 3 4 TRUE since hash $INV 4 2
./ws7.sh WS_seq_seq_n7_t4 "$H4" "$A3" 3 4 TRUE seq seq $INV,InvNoReplayV,InvNoHarm 4 2
