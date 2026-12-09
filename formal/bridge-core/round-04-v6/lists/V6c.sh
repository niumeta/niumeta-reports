#!/bin/bash
# C.2 #7 (c): latest execution when the honest reason holds on at most one day (NEWDELAYONE), current contract vs candidate;
# reachability of a legitimate cancel under the candidate; InvVetoRelease with RelD = 2 / 1
cd "$(dirname "$0")/.."; export LANE=big TMO=600
v2() { ./gen6.sh CoreV6VetoWd2 "V7_${5}_n${1}_a${3}_hv${4}$6" "TypeOK,InvVoidDelay,InvVetoBrake" "" "N = $1" "T_STOP = $2" "MAJ = 65" "A = $3" "HV = $4" "Rule = \"$5\"" "VL = 1" "RelD = 3" "Fine = FALSE"; }
for rule in CUR WD; do for a in 0 20 44 64; do v2 129 44 $a 44 $rule _delayone; done; done
./gen6.sh CoreV6VetoWd V6_WD_n129_a43_hv86_vl1_reach TypeOK,InvNoCancel "" "N = 129" "T_STOP = 44" "MAJ = 65" "A = 43" "HV = 86" 'Rule = "WD"' "VL = 1" "RelD = 3" "Fine = FALSE"
./gen6.sh CoreV6VetoWd V6_WD_n129_a44_hv44_vl1_reld2 TypeOK,InvVetoRelease "" "N = 129" "T_STOP = 44" "MAJ = 65" "A = 44" "HV = 44" 'Rule = "WD"' "VL = 1" "RelD = 2" "Fine = FALSE"
./gen6.sh CoreV6VetoWd V6_WD_n129_a44_hv44_vl1_reld1 TypeOK,InvVetoRelease "" "N = 129" "T_STOP = 44" "MAJ = 65" "A = 44" "HV = 44" 'Rule = "WD"' "VL = 1" "RelD = 1" "Fine = FALSE"
