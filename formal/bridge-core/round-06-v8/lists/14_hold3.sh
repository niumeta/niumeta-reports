#!/bin/bash
# C.2 #24 third pass (after 08_hold.sh): (i) hold for every instance with false periods of any length; (ii) candidate (B)
# plus the hold for every instance.  Run directly (not through runlist.sh): the runs take the run lock one by one and
# interleave with the long list that holds the queue lock (still one JVM at a time).
cd "$(dirname "$0")/.."; export TMO=300
H3='{h1, h2, h3}'; A2='{a1, a2}'
W() { n="$1"; inv="$2"; tmax="$3"; iss="$4"; shift 4; ./ws8b.sh "$n" "$H3" "$A2" 2 3 "TypeOK,$inv" "$tmax" 5 2 TRUE 1 1 v8s ISSUE_W="$iss" "$@"; }
W WS8g_holdall2_free_all       InvNoStaleVoid 5 1 Hold=2 HoldAll=TRUE
W WS8g_bind_holdall2_blip2_i2  InvNoStaleVoid,InvNoHarm 5 2 Hold=2 CondFalseMax=2 HoldAll=TRUE MergeRule='"bind"'
W WS8g_bind_holdall2_blip3_i2  InvNoStaleVoid 6 2 Hold=2 CondFalseMax=3 HoldAll=TRUE MergeRule='"bind"'
W WS8g_sign_holdall2_blip2_i2  InvNoStaleVoid 5 2 Hold=2 CondFalseMax=2 HoldAll=TRUE MergeRule='"sign"'
W WS8g_none_holdall2_blip2_i2  InvNoStaleVoid 5 2 Hold=2 CondFalseMax=2 HoldAll=TRUE
echo "$(date +%H:%M:%S) NOTE lists/14_hold3.sh finished" >> results.log
