#!/bin/bash
cd "$(dirname "$0")/.."; export TMO=300
H3='{h1, h2, h3}'; A2='{a1, a2}'
INV=TypeOK,InvNoReplay,InvNoReplayV,InvNoRejoin,InvNoHarm,InvNoStaleVoid,InvNoHoard,InvBanned,InvQuorum
./ws8.sh SMOKE8_v7_n5_t4 "$H3" "$A2" 2 3 $INV 4 3 2 TRUE 0 1 v7
./ws8.sh SMOKE8_v8s_n5_t4 "$H3" "$A2" 2 3 TypeOK,InvNoReplay,InvNoReplayV,InvNoRejoin,InvNoHarm,InvNoStaleVoid,InvNoHoard,InvBanned,InvQuorumV8,InvTolerant,InvNoAdvEnd 4 3 2 TRUE 0 1 v8s TrackAdv=TRUE
