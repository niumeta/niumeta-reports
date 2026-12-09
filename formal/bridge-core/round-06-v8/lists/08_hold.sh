#!/bin/bash
# appendix C.2 #24 (RESUME-1 hold, TLA-5 L-1), second pass with CoreV8WdSet2 after 02_p1.sh showed that every WS8h_* run
# violates InvNoStaleVoid through an ADVERSARY-started instance (no hold applies) into which honest stop signatures merge.
cd "$(dirname "$0")/.."; export TMO=600
H3='{h1, h2, h3}'; A2='{a1, a2}'
W() { n="$1"; inv="$2"; tmax="$3"; iss="$4"; shift 4; ./ws8b.sh "$n" "$H3" "$A2" 2 3 "TypeOK,$inv" "$tmax" 5 2 TRUE 1 1 v8s ISSUE_W="$iss" "$@"; }
# (a) the form L-1 described (instance started while the reason held): hold against the length of a false reading
W WS8g_nohold_blip1_H   InvNoStaleVoidH 5 1 CondFalseMax=1
W WS8g_hold2_blip1_H    InvNoStaleVoidH 5 1 Hold=2 CondFalseMax=1
W WS8g_hold2_blip2_H    InvNoStaleVoidH 5 1 Hold=2 CondFalseMax=2
W WS8g_hold2_blip3_H    InvNoStaleVoidH 6 1 Hold=2 CondFalseMax=3
W WS8g_hold1_blip1_H    InvNoStaleVoidH 5 1 Hold=1 CondFalseMax=1
W WS8g_hold1_blip2_H    InvNoStaleVoidH 5 1 Hold=1 CondFalseMax=2
# (b) every instance: the hold does not help (also when it applies to never-true instances)
W WS8g_hold2_blip1_all      InvNoStaleVoid 5 1 Hold=2 CondFalseMax=1
W WS8g_holdall2_blip1_all   InvNoStaleVoid 5 1 Hold=2 CondFalseMax=1 HoldAll=TRUE
W WS8g_hold2_free_all       InvNoStaleVoid 5 1 Hold=2
# (c) candidates: node rule only ("sign"), contract binding of merge signatures ("bind"); stop window 1 and 2 ticks
W WS8g_sign_hold2_blip1_i1  InvNoStaleVoid,InvNoHarm 5 1 Hold=2 CondFalseMax=1 MergeRule='"sign"'
W WS8g_sign_hold2_blip1_i2  InvNoStaleVoid 5 2 Hold=2 CondFalseMax=1 MergeRule='"sign"'
W WS8g_bind_hold2_blip1_i1  InvNoStaleVoid,InvNoHarm,InvNoReplay,InvNoReplayV 5 1 Hold=2 CondFalseMax=1 MergeRule='"bind"'
W WS8g_bind_hold2_blip1_i2  InvNoStaleVoid,InvNoHarm,InvNoReplay,InvNoReplayV 5 2 Hold=2 CondFalseMax=1 MergeRule='"bind"'
W WS8g_bind_hold2_blip2_i2  InvNoStaleVoid,InvNoHarm 5 2 Hold=2 CondFalseMax=2 MergeRule='"bind"'
W WS8g_bind_hold2_blip3_i2  InvNoStaleVoid 6 2 Hold=2 CondFalseMax=3 MergeRule='"bind"'
W WS8g_bind_hold2_free_i1   InvNoStaleVoid 5 1 Hold=2 MergeRule='"bind"'
echo "$(date +%H:%M:%S) NOTE lists/08_hold.sh finished" >> results.log
