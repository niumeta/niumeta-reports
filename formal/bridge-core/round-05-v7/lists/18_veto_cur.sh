#!/bin/bash
# C.2 #8 negative control done properly: the v6 contract (Rule CUR: no withdraw branch) must be run with Same = FALSE.
# (V7_CUR_n129_a44_hv44_vl1 of lists/04_veto.sh ran with Same = TRUE, which lets the honest vetoers inside the cell count
#  for the void although CUR has no withdrawal: not the v6 contract; that line is void.)
cd "$(dirname "$0")/.."; export FORCE=1 TMO=600
V() { ./gen7.sh CoreV7VetoWd "V7_${7}_n${2}_a${5}_hv${6}_vl${8}$1" "$9" "" "N = $2" "T_STOP = $3" "MAJ = $4" "A = $5" "HV = $6" "Rule = \"$7\"" "VL = $8" "RelD = ${12:-3}" "Fine = ${10:-FALSE}" "Same = ${11:-TRUE}"; }
V _v6 129 44 65 44 44 CUR 1 TypeOK,InvVetoRelease FALSE FALSE
V _v6 129 44 65 0 65 CUR 1 TypeOK,InvVetoRelease FALSE FALSE
V _v6 129 44 65 20 44 CUR 1 TypeOK,InvVetoRelease FALSE FALSE
echo "$(date +%H:%M:%S) NOTE lists/18_veto_cur.sh finished" >> results.log
