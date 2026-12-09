#!/bin/bash
# C.2 #13 (part): two-layer witness gate, CoreV9Dual.  Serial, small.
cd "$(dirname "$0")/.."; export TMO=120
d() { n=$1; inv=$2; shift 2; ./gen9.sh CoreV9Dual "$n" "$inv" "" "TTL = 3" "RP = 2" "TMAX = 10" "$@"; }
d U9_dual_off   TypeOK,InvDualGate,InvSetTtlPair,InvNoFrozenDual 'AdvLayer = "off"' 'GateMode = "v9"' 'RepinMode = "both"'
d U9_dual_advE  TypeOK,InvDualGate,InvSetTtlPair 'AdvLayer = "E"' 'GateMode = "v9"' 'RepinMode = "both"'
d U9_dual_advG  TypeOK,InvDualGate,InvSetTtlPair 'AdvLayer = "G"' 'GateMode = "v9"' 'RepinMode = "both"'
d U9n_single_advE TypeOK,InvDualGate 'AdvLayer = "E"' 'GateMode = "single"' 'RepinMode = "both"'
d U9n_flags_advG  TypeOK,InvDualGate 'AdvLayer = "G"' 'GateMode = "flags"' 'RepinMode = "both"'
d U9n_repin_Eonly_pair   TypeOK,InvSetTtlPair 'AdvLayer = "off"' 'GateMode = "v9"' 'RepinMode = "Eonly"'
d U9n_repin_Eonly_frozen TypeOK,InvNoFrozenDual 'AdvLayer = "off"' 'GateMode = "v9"' 'RepinMode = "Eonly"'
d U9p_stall_advG  ProbeNoStall 'AdvLayer = "G"' 'GateMode = "v9"' 'RepinMode = "both"'
echo "$(date +%H:%M:%S) NOTE lists/05_c2_dual.sh finished" >> results.log
