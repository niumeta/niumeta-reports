#!/bin/bash
# larger configurations of CoreV6WdSet now that dead signatures are garbage-collected (capped at 300 s)
cd "$(dirname "$0")/.."
export TMO=300 LANE=small FORCE=1
INV=TypeOK,InvNoReplay,InvNoRejoin,InvBanned,InvQuorum
H3='{h1, h2, h3}'; A2='{a1, a2}'; H4='{h1, h2, h3, h4}'; A1='{a1}'; A3='{a1, a2, a3}'
until grep -q 'GEN CoreV6WdSet WS_v6_n5_s_nolag .*lane=small' results.log && [ "$(grep -c 'GEN CoreV6WdSet WS_v6_n5_s_nolag ' results.log)" -ge 2 ]; do sleep 10; done
./ws8.sh WS_v6_n5_t4_nolag "$H3" "$A2" 2 3 TRUE since hash $INV 4 3 2 FALSE
./ws8.sh WS_v6_n5_h_t4 "$H4" "$A1" 2 3 TRUE since hash $INV 4 3 2 TRUE
./ws8.sh WS_seq_seq_n5_t4 "$H3" "$A2" 2 3 TRUE seq seq $INV,InvNoReplayV,InvNoHarm 4 3 2 TRUE
./ws8.sh WS_since_since_n5_t4 "$H3" "$A2" 2 3 TRUE since since $INV,InvNoReplayV,InvNoHarm 4 3 2 TRUE
./ws8.sh WS_v6_n5_t5 "$H3" "$A2" 2 3 TRUE since hash $INV 5 3 2 TRUE
./ws8.sh WS_seq_seq_n5_t5_nolag "$H3" "$A2" 2 3 TRUE seq seq $INV,InvNoReplayV,InvNoHarm 5 3 2 FALSE
./ws8.sh WS_v6_n7_t4 "$H4" "$A3" 3 4 TRUE since hash $INV 4 3 2 TRUE
./ws8.sh WS_seq_seq_n7_t4_nolag "$H4" "$A3" 3 4 TRUE seq seq $INV,InvNoReplayV,InvNoHarm 4 3 2 FALSE
./ws8.sh WS_hash_hash_n5_s_count "$H3" "$A2" 2 3 TRUE hash hash TypeOK,InvNoRejoin,InvBanned,InvQuorum 3 2 1 TRUE TRUE
