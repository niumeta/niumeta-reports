#!/bin/bash
# remainder of lists/04_veto.sh (stopped by PID): C.2 #8, voidVeto withdraw branch with both branches in one call (CoreV7VetoWd)
cd "$(dirname "$0")/.."; export TMO=600
V() { # V <suffix> N T MAJ A HV Rule VL invs [Fine] [Same] [RelD]
  ./gen7.sh CoreV7VetoWd "V7_${7}_n${2}_a${5}_hv${6}_vl${8}$1" "$9" "" "N = $2" "T_STOP = $3" "MAJ = $4" "A = $5" "HV = $6" "Rule = \"$7\"" "VL = $8" "RelD = ${12:-3}" "Fine = ${10:-FALSE}" "Same = ${11:-TRUE}"; }
ALL=TypeOK,InvVetoRelease,InvVetoBrake,InvVoidDelay
# regression (Same = FALSE is the round-4 candidate: 445 340 distinct states) and negative controls
V "" 129 44 65 44 44 CUR 1 TypeOK,InvVetoRelease
V "" 129 44 65 44 44 WD_NOLV 1 TypeOK,InvVoidDelay
# v7
for c in "44 1" "44 21" "44 43" "44 44" "44 64" "64 1" "65 0" "65 64" "86 0" "86 43"; do set -- $c; V "" 129 44 65 $2 $1 WD 1 $ALL; done
V "" 129 44 65 44 44 WD 0 $ALL
V "" 129 44 65 64 44 WD 2 $ALL
V "" 21 8 11 3 8 WD 1 $ALL; V "" 21 8 11 10 8 WD 1 $ALL
V "" 385 129 193 64 129 WD 1 $ALL; V "" 385 129 193 192 129 WD 1 $ALL
# InvVetoRelease boundary in days
V _reld2 129 44 65 44 44 WD 1 TypeOK,InvVetoRelease FALSE TRUE 2
V _reld1 129 44 65 44 44 WD 1 TypeOK,InvVetoRelease FALSE TRUE 1
V _reld2 129 44 65 64 44 WD 1 TypeOK,InvVetoRelease FALSE TRUE 2
V _reld1 129 44 65 1 44 WD 1 TypeOK,InvVetoRelease FALSE TRUE 1
echo "$(date +%H:%M:%S) NOTE lists/04b_veto.sh finished" >> results.log
