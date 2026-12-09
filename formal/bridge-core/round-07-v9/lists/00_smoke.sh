#!/bin/bash
# smoke + regression of CoreV9WdSet with the v9 switches off (= CoreV8WdSet2: 20 942 / 17 831 / 17 689 distinct states)
cd "$(dirname "$0")/.."; export TMO=300
H3='{h1, h2, h3}'; A2='{a1, a2}'
W() { n="$1"; inv="$2"; tmax="$3"; iss="$4"; pre="$5"; shift 5; ./ws9.sh "$n" "$H3" "$A2" 2 3 "TypeOK,$inv" "$tmax" 5 2 TRUE 1 1 "$pre" ISSUE_W="$iss" "$@"; }
W WS9r_bind_holdall2_blip2_i2  InvNoStaleVoid,InvNoHarm 5 2 v8s Hold=2 CondFalseMax=2 HoldAll=TRUE MergeRule='"bind"'
W WS9r_sign_holdall2_blip2_i2  InvNoStaleVoid 5 2 v8s Hold=2 CondFalseMax=2 HoldAll=TRUE MergeRule='"sign"'
W WS9r_bind_hold2_blip1_i2     InvNoStaleVoid 5 2 v8s Hold=2 CondFalseMax=1 MergeRule='"bind"'
W WS9s_v9_h2_b2                InvNoStaleVoid,InvNoHarm,InvJoinBound,InvRelease,InvNoStaleAlpha 5 2 v9 Hold=2 CondFalseMax=2
echo "$(date +%H:%M:%S) NOTE lists/00_smoke.sh finished" >> results.log
