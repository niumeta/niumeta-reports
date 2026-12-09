#!/bin/bash
# C.2 #27 rerun: every P8* run of 04_p2.sh died on an operator-precedence error in CoreV8Repin.tla (line 47; no result).
# CoreV8Repin2.tla = the same module with the two IF expressions parenthesised.  Also: exact regression of the tier module
# with the two v8 ghosts frozen (CoreV8TierR), and T8_multi with a longer cap.
cd "$(dirname "$0")/.."; export TMO=600
rp() { name="$1"; invs="$2"; props="$3"; shift 3; ./gen8.sh CoreV8Repin2 "$name" "TypeOK,$invs" "$props" "$@"; }
P3='PD = {2, 9, 16}'
rp P8n_slot1_vb3_vl1 InvRepinLands "" "$P3" "SLOTS = 1" "VB = 3" "VRP = 0" "VADD = 0" "VCAP = 9" "VLAT = 1" 'Install = "later"' 'ExecOrder = "all"'
rp P8_slot1_vb3_vl0  InvRepinLands,InvSlotFree "" "$P3" "SLOTS = 1" "VB = 3" "VRP = 0" "VADD = 0" "VCAP = 9" "VLAT = 0" 'Install = "later"' 'ExecOrder = "all"'
rp P8n_slot1_vb4_vl0 InvRepinLands "" "$P3" "SLOTS = 1" "VB = 4" "VRP = 0" "VADD = 0" "VCAP = 9" "VLAT = 0" 'Install = "later"' 'ExecOrder = "all"'
rp P8n_anyinstall InvLaterPin "" "$P3" "SLOTS = 4" "VB = 2" "VRP = 0" "VADD = 0" "VCAP = 9" "VLAT = 0" 'Install = "any"' 'ExecOrder = "one"'
for vb in 3 5 6; do rp P8_slot4_vb${vb}_vl0 InvRepinLands,InvSlotFree,InvLaterPin PinMonotone "$P3" "SLOTS = 4" "VB = $vb" "VRP = 0" "VADD = 0" "VCAP = 9" "VLAT = 0" 'Install = "later"' 'ExecOrder = "all"'; done
for vb in 4 5; do rp P8_slot4_vb${vb}_vl1 InvRepinLands,InvSlotFree,InvLaterPin PinMonotone "$P3" "SLOTS = 4" "VB = $vb" "VRP = 0" "VADD = 0" "VCAP = 9" "VLAT = 1" 'Install = "later"' 'ExecOrder = "all"'; done
rp P8_slot4_one_order InvRepinLands,InvSlotFree,InvLaterPin PinMonotone "$P3" "SLOTS = 4" "VB = 5" "VRP = 0" "VADD = 0" "VCAP = 9" "VLAT = 0" 'Install = "later"' 'ExecOrder = "one"'
rp P8w_chain1_vl0 InvRepinLands "" "$P3" "SLOTS = 4" "VB = 0" "VRP = 7" "VADD = 1" "VCAP = 4" "VLAT = 0" 'Install = "later"' 'ExecOrder = "all"'
rp P8w_chain1_vl1 InvRepinLands "" "$P3" "SLOTS = 4" "VB = 0" "VRP = 7" "VADD = 1" "VCAP = 4" "VLAT = 1" 'Install = "later"' 'ExecOrder = "all"'
rp P8w_chain2_vl0 InvRepinLands "" "$P3" "SLOTS = 4" "VB = 0" "VRP = 7" "VADD = 2" "VCAP = 8" "VLAT = 0" 'Install = "later"' 'ExecOrder = "all"'
rp P8w_chain1_early InvRepinLands "" "PD = {0, 7, 14}" "SLOTS = 4" "VB = 0" "VRP = 7" "VADD = 1" "VCAP = 4" "VLAT = 0" 'Install = "later"' 'ExecOrder = "all"'
rp P8w_chain1_vb4_vl0 InvRepinLands "" "$P3" "SLOTS = 4" "VB = 4" "VRP = 7" "VADD = 1" "VCAP = 4" "VLAT = 0" 'Install = "later"' 'ExecOrder = "all"'
rp P8w_chain2_vl1 InvRepinLands "" "$P3" "SLOTS = 4" "VB = 0" "VRP = 7" "VADD = 2" "VCAP = 8" "VLAT = 1" 'Install = "later"' 'ExecOrder = "all"'
rp P8p_nopin ProbeNoPin "" "$P3" "SLOTS = 4" "VB = 5" "VRP = 0" "VADD = 0" "VCAP = 9" "VLAT = 0" 'Install = "later"' 'ExecOrder = "all"'
ALL7=InvSunsetNoExtend,InvSunsetEitherFirst,InvNoDepAfterHeight,InvTierDeterministic,InvOpenKofM,InvRunoffExitReachable,InvNoOneWay,InvNoG2Single
./gen8.sh CoreV8TierR T8r_v7_base_exact "TypeOK,$ALL7" TierMonotone "M = 4" "K = 3" "NH = 2" "SUN = 6" "EX = 4" "NSet = {3, 9, 20, 262}" "HaltOK = TRUE" "SkipBud = 99" 'CountMode = "kofm"' 'SunsetMode = "both"' "Mut = {}" "MultiShard = FALSE" "FastChain = FALSE" 'RunoffMode = "v7"'
echo "$(date +%H:%M:%S) NOTE lists/09_repin.sh finished" >> results.log
