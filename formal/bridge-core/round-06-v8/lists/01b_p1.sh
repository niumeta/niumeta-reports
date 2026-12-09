#!/bin/bash
# PRIORITY 1 (CRV freeze): appendix C.2 #17, #18, #29 (supersedes 01_p1.sh).
cd "$(dirname "$0")/.."; export TMO=600
g() { ./gen8.sh "$@"; }
# ---------- #17 arithmetic: five classes, every n, every a ----------
CI=InvThresholds,InvPartition,InvHM,InvH,InvB,InvVoidable,InvOnceArith,InvM,InvStopVsAct,InvBrakeReach,InvBrakeReachM3
g CoreV8Class K8n_fix99_n10   InvThresholds "" "NS = {10}" 'Mode = "fix99"'
g CoreV8Class K8n_half_n10    InvVoidable "" "NS = {10}" 'Mode = "half"'
g CoreV8Class K8n_half_n13    InvBrakeReachM3 "" "NS = {13}" 'Mode = "half"'
MCEXTRA='MC_NS == 7..128' g CoreV8Class K8_bft_7_128    $CI "" "NS <- MC_NS" 'Mode = "bft"'
MCEXTRA='MC_NS == 21..385' g CoreV8Class K8_bft_21_385   $CI "" "NS <- MC_NS" 'Mode = "bft"'
g CoreV8Class K8_d1_129       $CI "" "NS = {129}" 'Mode = "d1"'
MCEXTRA='MC_NS == 7..128' g CoreV8Class K8o_brakeM      InvBrakeReachM "" "NS <- MC_NS" 'Mode = "bft"'
g CoreV8Class K8o_brakeM_129  InvBrakeReachM "" "NS = {129}" 'Mode = "d1"'
g CoreV8Class K8o_classb      InvNoB "" "NS = {7, 10, 13, 20, 40, 128}" 'Mode = "bft"'
# ---------- #18 D1 window ----------
DW="EPOCH = 7 MAXAGE = 26 TLOCK = 21 TMAX = 84 EXITD = 35 ALIVE2 = 14"
d1() { name="$1"; invs="$2"; props="$3"; shift 3; ./gen8.sh CoreV8D1Win "$name" "$invs" "$props" "EPOCH = 7" "MAXAGE = 26" "TLOCK = 21" "EXITD = 35" "ALIVE2 = 14" "$@"; }
DI=TypeOK,InvD1Window,InvNoPostSunsetAct,InvGovDead,InvNoHonestReject,InvCanSign
d1 D8n_extend   TypeOK,InvD1Window "" "SunH = 35" "SunE = 35" "TMAX = 84" "NVals = {6, 10, 128, 129}" 'Mode = "extend"' "WithExit = FALSE"
d1 D8n_postact  TypeOK,InvNoPostSunsetAct "" "SunH = 35" "SunE = 35" "TMAX = 84" "NVals = {6, 10, 128, 129}" 'Mode = "postact"' "WithExit = FALSE"
d1 D8n_genesis  TypeOK,InvNoHonestReject "" "SunH = 35" "SunE = 35" "TMAX = 84" "NVals = {6, 10, 128, 129}" 'Mode = "genesis"' "WithExit = FALSE"
d1 D8n_fix99    TypeOK,InvCanSign "" "SunH = 35" "SunE = 35" "TMAX = 84" "NVals = {6, 10, 128, 129}" 'Mode = "fix99"' "WithExit = FALSE"
for sh in 28 35 42; do
  d1 D8_v8_h${sh}_e35 $DI WindowLatch "SunH = $sh" "SunE = 35" "TMAX = 84" "NVals = {6, 7, 10, 128, 129}" 'Mode = "v8"' "WithExit = FALSE"
done
d1 D8_v8_exit_h35_e35 $DI,InvNoFreeze WindowLatch "SunH = 35" "SunE = 35" "TMAX = 98" "NVals = {10, 129}" 'Mode = "v8"' "WithExit = TRUE"
d1 D8_v8_exit_small   $DI,InvNoFreeze WindowLatch "SunH = 35" "SunE = 35" "TMAX = 140" "NVals = {10}" 'Mode = "v8"' "WithExit = TRUE"
d1 D8p_first_h28_e35  ProbeFirstBranch "" "SunH = 28" "SunE = 35" "TMAX = 84" "NVals = {10, 129}" 'Mode = "v8"' "WithExit = FALSE"
d1 D8p_first_h14_e56  ProbeFirstBranch "" "SunH = 14" "SunE = 56" "TMAX = 84" "NVals = {10, 129}" 'Mode = "v8"' "WithExit = FALSE"
d1 D8p_first_h42_e35  ProbeFirstBranch "" "SunH = 42" "SunE = 35" "TMAX = 84" "NVals = {10, 129}" 'Mode = "v8"' "WithExit = FALSE"
d1 D8p_smallapprove   ProbeNoSmallApprove "" "SunH = 35" "SunE = 35" "TMAX = 84" "NVals = {10, 129}" 'Mode = "v8"' "WithExit = FALSE"
d1 D8p_129aftersunset ProbeNo129AfterSunset "" "SunH = 35" "SunE = 35" "TMAX = 84" "NVals = {10, 129}" 'Mode = "v8"' "WithExit = FALSE"
d1 D8p_dropstuck      ProbeNoDropStuck "" "SunH = 70" "SunE = 70" "TMAX = 84" "NVals = {10, 128, 129}" 'Mode = "v8"' "WithExit = FALSE"
# ---------- #29 pkRoot ----------
RC='Hc = {c1, c2}'; RO='Ho = {o1}'; RN='Hn = {n1}'; RA='Ad = {a1, a2}'
RS="SYMMETRY Sym"
r() { name="$1"; invs="$2"; shift 2; MCEXTRA='Sym == Permutations(Hc) \cup Permutations(Ad)' CFGEXTRA="SYMMETRY Sym" ./gen8.sh CoreV8Root "$name" "$invs" "" "$RC" "$RO" "$RN" "$RA" "T_STOP = 2" "MAJ = 3" "$@"; }
r R8n_v7bind_replay TypeOK,InvNoCrossReplay "BindRoot = FALSE" "KeyRoot = TRUE" "MaxFlip = 2"
r R8n_v7bind_harm   TypeOK,InvNoCrossHarm   "BindRoot = FALSE" "KeyRoot = TRUE" "MaxFlip = 2"
r R8n_v7key_veto    TypeOK,InvVetoReach     "BindRoot = TRUE" "KeyRoot = FALSE" "MaxFlip = 2"
r R8_v8             TypeOK,InvNoCrossReplay,InvNoCrossHarm,InvVetoReach "BindRoot = TRUE" "KeyRoot = TRUE" "MaxFlip = 3"
MCEXTRA='Sym == Permutations(Hc) \cup Permutations(Ad) \cup Permutations(Ho) \cup Permutations(Hn)' CFGEXTRA="SYMMETRY Sym" ./gen8.sh CoreV8Root R8_v8_n7 TypeOK,InvNoCrossReplay,InvNoCrossHarm,InvVetoReach "" 'Hc = {c1, c2}' 'Ho = {o1, o2}' 'Hn = {n1, n2}' 'Ad = {a1, a2, a3}' "T_STOP = 3" "MAJ = 4" "BindRoot = TRUE" "KeyRoot = TRUE" "MaxFlip = 2"
echo "$(date +%H:%M:%S) NOTE lists/01b_p1.sh finished" >> results.log
