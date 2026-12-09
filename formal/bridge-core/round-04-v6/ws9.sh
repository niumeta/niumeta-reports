#!/bin/bash
# usage: ws9.sh <name> <Hon set> <Adv set> <T> <MAJ> <BindWd> <BindVoid> <invs> <TMAX> <TTL> <GRACE> <SignLag> <VoidW>
HERE="$(cd "$(dirname "$0")" && pwd)"
CFGEXTRA="SYMMETRY Sym" "$HERE/gen6.sh" CoreV6WdSet2 "$1" "$8" "" "Hon = $2" "Adv = $3" "T_STOP = $4" "MAJ = $5" "TMAX = $9" "TTL = ${10}" "ISSUE_W = 1" "GRACE = ${11}" "MaxInst = 2" "Ban = TRUE" "BindWd = \"$6\"" "BindVoid = \"$7\"" "SignLag = ${12}" "CountInv = FALSE" "VoidW = ${13}"
