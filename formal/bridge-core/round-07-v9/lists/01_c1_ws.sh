#!/bin/bash
# C.1 #1 (N-1: empty withdrawal set skipped) and C.1 #2 (N-2: STOP_NEW / STOP_JOIN + per-instance hold on the reason
# timeline + RESUME-5), message layer CoreV9WdSet.  Serial; C.1 items: TMO up to 1800 s.
cd "$(dirname "$0")/.."
H3='{h1, h2, h3}'; A2='{a1, a2}'; H4='{h1, h2, h3, h4}'; A3='{a1, a2, a3}'; H5='{h1, h2, h3, h4, h5}'; A4='{a1, a2, a3, a4}'; A1='{a1}'
B9=TypeOK,InvNoReplay,InvNoReplayV,InvNoRejoin,InvNoHarm,InvNoStaleVoid,InvNoHoard,InvBanned,InvQuorumV8,InvTolerant,InvNoAdvEnd,InvJoinBound
export TMO=600
# ---- #1 positive: v9 preset (EmptyWd = skip + the v9 stop kinds), the round-6 shapes
./ws9.sh WS9_n5_t4_nolag  "$H3" "$A2" 2 3 $B9,InvNoInval 4 3 2 FALSE 0 1 v9 TrackAdv=TRUE CountInv=TRUE
./ws9.sh WS9_n5_t5_nolag  "$H3" "$A2" 2 3 $B9 5 3 2 FALSE 0 1 v9 TrackAdv=TRUE
./ws9.sh WS9_n5_h_t4      "$H4" "$A1" 2 3 $B9 4 3 2 FALSE 0 1 v9 TrackAdv=TRUE
./ws9.sh WS9_n5_inst3_t5  "$H3" "$A2" 2 3 $B9 5 2 1 FALSE 0 1 v9 TrackAdv=TRUE MaxInst=3
./ws9.sh VS9_n5_t4        "$H3" "$A2" 2 3 TypeOK,InvNoReplay,InvNoReplayV,InvNoRejoin,InvNoHarm,InvNoStaleVoid,InvNoHoard,InvBanned,InvQuorumV8,InvTolerant,InvNoAdvEnd 4 99 2 FALSE 0 1 v8s TrackAdv=TRUE MaxInst=1 ISSUE_W=99 'BindWd="since"' 'BindVoid="since"'
# ---- #1 negative controls
./ws9.sh WS9n_emptyrevert_n5 "$H3" "$A2" 2 3 TypeOK,InvTolerant 4 3 2 FALSE 0 1 v9 'EmptyWd="revert"'
./ws9.sh WS9n_noleft_n5      "$H3" "$A2" 2 3 TypeOK,InvTolerant 4 3 2 FALSE 0 1 v9 Leftover=FALSE
# ---- #2: N = 5, void window 1 tick, stop signatures valid 2 ticks (late landing possible), TMAX 6
W() { n="$1"; inv="$2"; tmax="$3"; shift 3; ./ws9.sh "$n" "$H3" "$A2" 2 3 "TypeOK,$inv" "$tmax" 5 2 TRUE 1 1 v9 ISSUE_W=2 "$@"; }
P2=InvNoStaleVoid,InvNoHarm,InvNoReplay,InvNoReplayV,InvJoinBound,InvRelease,InvNoStaleAlpha
# premise: after the first true reading every false reading is <= the hold  => no stale void at all
W WS9h_h1_b1      $P2 6 Hold=1 CondFalseMax=1
W WS9h_h2_b1      $P2 6 Hold=2 CondFalseMax=1
W WS9h_h2_b2      $P2 6 Hold=2 CondFalseMax=2
W WS9h_h2_b2_i3   $P2 6 Hold=2 CondFalseMax=2 MaxInst=3
W WS9h_h2_b2_pre  $P2 6 Hold=2 CondFalseMax=2 'R5="prenew"'
W WS9h_h2_b2_vw2  $P2 6 Hold=2 CondFalseMax=2 VoidW=2
# residual (gamma): false reading > hold; the bait form (alpha), I-65 and InvRelease must still hold
W WS9g_h1_b2      InvNoStaleVoid 6 Hold=1 CondFalseMax=2
W WS9g_h2_b3      InvNoStaleVoid 7 Hold=2 CondFalseMax=3
W WS9a_h1_b2      InvJoinBound,InvRelease,InvNoStaleAlpha,InvNoReplay,InvNoReplayV 6 Hold=1 CondFalseMax=2
W WS9a_h2_b3      InvJoinBound,InvRelease,InvNoStaleAlpha,InvNoReplay,InvNoReplayV 7 Hold=2 CondFalseMax=3
W WS9a_h2_free    InvJoinBound,InvRelease,InvNoStaleAlpha,InvNoReplay,InvNoReplayV 6 Hold=2
W WS9a_h1_free    InvJoinBound,InvRelease,InvNoStaleAlpha,InvNoReplay,InvNoReplayV 6 Hold=1
# negative controls
W WS9n_nobind_h2_b2   InvNoStaleVoid 6 Hold=2 CondFalseMax=2 'MergeRule="none"'
W WS9n_nobind_join    InvJoinBound   6 Hold=2 CondFalseMax=2 'MergeRule="none"'
W WS9n_noR5_h2_b2     InvNoStaleVoid 6 Hold=2 CondFalseMax=2 'R5="none"'
W WS9n_holdinst_h2    InvRelease     6 Hold=2 CondFalseMax=2 'HoldMode="inst"'
W WS9n_v8hold_h2_b2   InvNoStaleVoid 6 Hold=2 CondFalseMax=2 'HoldMode="v8"'
# observations: node rule (A) alone / v8 "bind" alone on the v9 reason timeline
W WS9o_signonly_h2_b2 InvNoStaleVoid 6 Hold=2 CondFalseMax=2 'MergeRule="sign"'
W WS9o_v8bind_h2_b2   InvNoStaleVoid 6 Hold=2 CondFalseMax=2 'MergeRule="bind"'
# ---- #1 larger N (long)
export TMO=1800
./ws9.sh WS9_n7_t4_nolag  "$H4" "$A3" 3 4 $B9 4 3 2 FALSE 0 1 v9 TrackAdv=TRUE
./ws9.sh WS9h_n7_h2_b2    "$H4" "$A3" 3 4 TypeOK,$P2 5 5 2 TRUE 1 1 v9 ISSUE_W=2 Hold=2 CondFalseMax=2
echo "$(date +%H:%M:%S) NOTE lists/01_c1_ws.sh finished" >> results.log
