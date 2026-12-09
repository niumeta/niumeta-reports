#!/bin/bash
# long runs and follow-ups: C.1 #1 / #2 at N = 7 (literal reading), remaining blip x hold cell.  Serial.
cd "$(dirname "$0")/.."
H3='{h1, h2, h3}'; A2='{a1, a2}'; H4='{h1, h2, h3, h4}'; A3='{a1, a2, a3}'
B9=TypeOK,InvNoReplay,InvNoReplayV,InvNoRejoin,InvNoHarm,InvNoStaleVoid,InvNoHoard,InvBanned,InvQuorumV8,InvTolerant,InvNoAdvEnd,InvJoinBound
TMO=300 ./ws9b.sh WS9g_lit_h1_b3 "$H3" "$A2" 2 3 TypeOK,InvNoStaleVoid 7 5 2 TRUE 1 1 v9 ISSUE_W=2 Hold=1 CondFalseMax=3 InSetJoin=FALSE
export TMO=1800
./ws9b.sh WS9_lit_n7_t4_nolag "$H4" "$A3" 3 4 $B9 4 3 2 FALSE 0 1 v9 TrackAdv=TRUE InSetJoin=FALSE
./ws9.sh  WS9_n7_t5_nolag     "$H4" "$A3" 3 4 $B9 5 3 2 FALSE 0 1 v9 TrackAdv=TRUE
echo "$(date +%H:%M:%S) NOTE lists/06_long.sh finished" >> results.log
