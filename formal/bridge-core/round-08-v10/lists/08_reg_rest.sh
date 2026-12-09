#!/bin/bash
# C.1 A #15: round-7 items #1 #5 #6 #7 #8 #10 - representative configurations again in the round-8 tree.  The modules of
# #6 #7 #8 (CoreV9Repin, CoreV8Wd2, CoreV8Class2) and CoreV9Dual have no v10 switch (v10 does not change their rules) and are
# taken unchanged from ../v9, ../v8: the state counts must equal R7-7.  (#1 / #2: WS10r_* in lists/03; #5: D10r*_roster /
# nofreeze pairs; #10 vo capacity: C10r_* in lists/03.)
cd "$(dirname "$0")/.."; export TMO=420
./rp10.sh P10r_chain1_vl0 TypeOK,InvRepinLands,InvSlotFree VLAT=0
./rp10.sh P10r_chain2_vl0 TypeOK,InvRepinLands,InvSlotFree VLAT=0 VADD=2 VCAP=8
I2=TypeOK,InvNoNewLever2,InvBrake,InvRelease,InvOnce,InvBelow,InvNoAdvEnd
./wd10.sh M10r_v8_n129_hs30_a43 129 44 65 43 30 24 1 1 V7 since $I2 v8
CI=InvThresholds,InvPartition,InvHM,InvH,InvB,InvVoidable,InvOnceArith,InvM,InvStopVsAct,InvBrakeReach,InvBrakeReachM3
MCEXTRA='MC_NS == 7..128' ./gen10.sh CoreV8Class2 K10r_strict_7_128 $CI "" "NS <- MC_NS" 'Mode = "bft"' 'MDef = "strict"'
./gen10.sh CoreV8Class2 K10r_strict_d1_129 $CI "" "NS = {129}" 'Mode = "d1"' 'MDef = "strict"'
d() { n=$1; inv=$2; shift 2; ./gen10.sh CoreV9Dual "$n" "$inv" "" "TTL = 3" "RP = 2" "TMAX = 10" "$@"; }
d U10r_dual_off   TypeOK,InvDualGate,InvSetTtlPair,InvNoFrozenDual 'AdvLayer = "off"' 'GateMode = "v9"' 'RepinMode = "both"'
d U10r_dual_advE  TypeOK,InvDualGate,InvSetTtlPair 'AdvLayer = "E"' 'GateMode = "v9"' 'RepinMode = "both"'
d U10r_dual_advG  TypeOK,InvDualGate,InvSetTtlPair 'AdvLayer = "G"' 'GateMode = "v9"' 'RepinMode = "both"'
d U10n_single_advE TypeOK,InvDualGate 'AdvLayer = "E"' 'GateMode = "single"' 'RepinMode = "both"'
d U10n_flags_advG  TypeOK,InvDualGate 'AdvLayer = "G"' 'GateMode = "flags"' 'RepinMode = "both"'
d U10n_repin_Eonly_frozen TypeOK,InvNoFrozenDual 'AdvLayer = "off"' 'GateMode = "v9"' 'RepinMode = "Eonly"'
echo "$(date +%H:%M:%S) NOTE lists/08_reg_rest.sh finished" >> results.log
