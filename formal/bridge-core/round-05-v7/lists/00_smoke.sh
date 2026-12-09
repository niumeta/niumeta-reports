#!/bin/bash
# smoke test of the runner and of CoreV7WdSet (v7 rules, smallest horizon)
cd "$(dirname "$0")/.."; export TMO=300 FORCE=1
H3='{h1, h2, h3}'; A2='{a1, a2}'
INV=TypeOK,InvNoReplay,InvNoReplayV,InvNoRejoin,InvNoHarm,InvNoStaleVoid,InvNoHoard,InvBanned,InvQuorum
./ws.sh SMOKE_v7_n5_s "$H3" "$A2" 2 3 seq seq $INV 3 2 1 TRUE 0 1 TRUE
