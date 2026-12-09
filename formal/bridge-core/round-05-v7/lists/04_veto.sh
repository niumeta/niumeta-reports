#!/bin/bash
# (a) K-1 lever as a metric (round-4 form): reason gone after one step (CondMax 1); NEWBLK with / without the adversary's own
#     withdrawals.  (b) C.2 #8 / #9: voidVeto withdraw branch with both branches in one call (CoreV7VetoWd, Same = TRUE).
cd "$(dirname "$0")/.."; export FORCE=1 TMO=600
for aw in TRUE FALSE; do
  ./wd.sh W7m_V6_n129_a44_vl23_voidable_cm1_aw$aw 129 44 65 44 44 24 1 23 V6 voidable TypeOK $aw FALSE TRUE 1
  ./wd.sh W7m_V7_n129_a44_vl23_cm1_aw$aw 129 44 65 44 44 24 1 23 V7 since TypeOK $aw FALSE TRUE 1
  ./wd.sh W7m_V7_n129_a44_vl22_cm1_aw$aw 129 44 65 44 44 24 1 22 V7 since TypeOK $aw FALSE TRUE 1
  ./wd.sh W7m_V7_n129_a44_vl1_cm1_aw$aw 129 44 65 44 44 24 1 1 V7 since TypeOK $aw FALSE TRUE 1
  ./wd.sh W7m_V7_n129_a64_vl1_cm1_aw$aw 129 44 65 64 44 24 1 1 V7 since TypeOK $aw FALSE TRUE 1
done
V() { # V <suffix> N T MAJ A HV Rule VL invs [Fine] [Same] [RelD]
  ./gen7.sh CoreV7VetoWd "V7_${7}_n${2}_a${5}_hv${6}_vl${8}$1" "$9" "" "N = $2" "T_STOP = $3" "MAJ = $4" "A = $5" "HV = $6" "Rule = \"$7\"" "VL = $8" "RelD = ${12:-3}" "Fine = ${10:-FALSE}" "Same = ${11:-TRUE}"; }
ALL=TypeOK,InvVetoRelease,InvVetoBrake,InvVoidDelay
# regression (Same = FALSE is the round-4 candidate: 445 340 distinct states) and negative controls
V _same0 129 44 65 44 44 WD 1 $ALL FALSE FALSE
V "" 129 44 65 44 44 CUR 1 TypeOK,InvVetoRelease
V "" 129 44 65 44 44 WD_NOLV 1 TypeOK,InvVoidDelay
# v7
for c in "44 0" "44 1" "44 21" "44 43" "44 44" "44 64" "64 1" "65 0" "65 64" "86 0" "86 43"; do set -- $c; V "" 129 44 65 $2 $1 WD 1 $ALL; done
V "" 129 44 65 44 44 WD 0 $ALL
V "" 129 44 65 64 44 WD 2 $ALL
V "" 21 8 11 3 8 WD 1 $ALL; V "" 21 8 11 10 8 WD 1 $ALL
V "" 385 129 193 64 129 WD 1 $ALL; V "" 385 129 193 192 129 WD 1 $ALL
# InvVetoRelease boundary in days
V _reld2 129 44 65 44 44 WD 1 TypeOK,InvVetoRelease FALSE TRUE 2
V _reld1 129 44 65 44 44 WD 1 TypeOK,InvVetoRelease FALSE TRUE 1
V _reld2 129 44 65 64 44 WD 1 TypeOK,InvVetoRelease FALSE TRUE 2
V _reld1 129 44 65 1 44 WD 1 TypeOK,InvVetoRelease FALSE TRUE 1
# C.2 #9: the adversary joins / leaves one seat at a time (capped)
export TMO=1500
V _fine 129 44 65 44 44 WD 1 $ALL TRUE
V _fine 129 44 65 64 44 WD 1 $ALL TRUE
echo "$(date +%H:%M:%S) NOTE lists/04_veto.sh finished" >> results.log
