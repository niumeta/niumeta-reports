#!/bin/bash
# usage: ws8.sh <name> <Hon set> <Adv set> <T> <MAJ> <Ban> <BindWd> <BindVoid> <invs> <TMAX> <TTL> <GRACE> <SignLag> [CountInv]
HERE="$(cd "$(dirname "$0")" && pwd)"
CFGEXTRA="SYMMETRY Sym" "$HERE/gen6.sh" CoreV6WdSet "$1" "$9,TrackInv,TrackXtra" "" "Hon = $2" "Adv = $3" "T_STOP = $4" "MAJ = $5" "TMAX = ${10}" "TTL = ${11}" "ISSUE_W = 1" "GRACE = ${12}" "MaxInst = 2" "Ban = $6" "BindWd = \"$7\"" "BindVoid = \"$8\"" "SignLag = ${13}" "CountInv = ${14:-FALSE}"
