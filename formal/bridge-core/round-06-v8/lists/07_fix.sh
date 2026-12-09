#!/bin/bash
# follow-ups of lists 01b / 02: (a) K8_text_odd_7_128 failed to parse in 02_p1.sh (the bound variable n of MC_NS clashed with
# the module variable n; no result) - rerun; (b) D1 window: how long after the HEIGHT sunset a small act[0] keeps signing
cd "$(dirname "$0")/.."; export TMO=600
CI=InvThresholds,InvPartition,InvHM,InvH,InvB,InvVoidable,InvOnceArith,InvM,InvStopVsAct,InvBrakeReach,InvBrakeReachM3
MCEXTRA='MC_NS == {x \in 7..128 : x % 2 = 1}' ./gen8.sh CoreV8Class2 K8_text_odd_7_128 $CI "" "NS <- MC_NS" 'Mode = "bft"' 'MDef = "text"'
MCEXTRA='MC_NS == {x \in 21..385 : x % 2 = 1}' ./gen8.sh CoreV8Class2 K8_text_odd_21_385 $CI "" "NS <- MC_NS" 'Mode = "bft"' 'MDef = "text"'
d1() { name="$1"; invs="$2"; ex="$3"; shift 3; MCEXTRA="$ex" ./gen8.sh CoreV8D1Win "$name" "$invs" "" "EPOCH = 7" "MAXAGE = 26" "TLOCK = 21" "EXITD = 35" "ALIVE2 = 14" "TMAX = 84" "NVals = {10, 129}" 'Mode = "v8"' "WithExit = FALSE" "$@"; }
# SunH = 15 (one day after an epoch boundary), SunE = 70: the last in-window record has snapshot 14 and signs until day 40
d1 D8p_overhang_25 ProbeX 'ProbeX == ~(approved /\ act0.n < 129 /\ now >= SunH + 25)' "SunH = 15" "SunE = 70"
d1 D8_overhang_26  ProbeX 'ProbeX == ~(approved /\ act0.n < 129 /\ now >= SunH + 26)' "SunH = 15" "SunE = 70"
d1 D8_overhang_sunE ProbeX 'ProbeX == ~(approved /\ act0.n < 129 /\ now >= SunE)' "SunH = 15" "SunE = 30"
echo "$(date +%H:%M:%S) NOTE lists/07_fix.sh finished" >> results.log
