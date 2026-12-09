#!/bin/bash
# K-2: void signatures have no expiry (CoreV6WdSet2)
cd "$(dirname "$0")/.."
export TMO=${TMO:-240} LANE=big FORCE=1
H3='{h1, h2, h3}'; A2='{a1, a2}'
./ws9.sh WX_v6_stalevoid "$H3" "$A2" 2 3 since hash TypeOK,InvNoStaleVoid 4 3 2 TRUE 99
./ws9.sh WX_seq_stalevoid "$H3" "$A2" 2 3 seq seq TypeOK,InvNoStaleVoid 4 3 2 TRUE 99
./ws9.sh WX_seq_voidw0_s "$H3" "$A2" 2 3 seq seq TypeOK,InvNoStaleVoid,InvNoReplay,InvNoReplayV,InvNoHarm,InvNoRejoin 3 2 1 TRUE 0
./ws9.sh WX_seq_voidw0_s_nolag "$H3" "$A2" 2 3 seq seq TypeOK,InvNoStaleVoid,InvNoReplay,InvNoReplayV,InvNoHarm,InvNoRejoin 3 2 1 FALSE 0
./ws9.sh WX_seq_voidw1 "$H3" "$A2" 2 3 seq seq TypeOK,InvNoStaleVoid 4 3 2 TRUE 1
