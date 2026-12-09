#!/bin/bash
# usage: ws.sh <name> <Hon set> <Adv set> <T> <MAJ> <BindWd> <BindVoid> <invs> <TMAX> <TTL> <GRACE> <SignLag> <VoidW> <WdW> <Atomic> [CondHold] [VoidAtStart] [CountInv] [MaxInst] [ISSUE_W] [Ban]
HERE="$(cd "$(dirname "$0")" && pwd)"
CFGEXTRA="SYMMETRY Sym" "$HERE/gen7.sh" CoreV7WdSet "$1" "$8,TrackInv" "" "Hon = $2" "Adv = $3" "T_STOP = $4" "MAJ = $5" "TMAX = $9" "TTL = ${10}" "ISSUE_W = ${20:-1}" "GRACE = ${11}" "MaxInst = ${19:-2}" "Ban = ${21:-TRUE}" "BindWd = \"$6\"" "BindVoid = \"$7\"" "SignLag = ${12}" "CountInv = ${18:-FALSE}" "VoidW = ${13}" "WdW = ${14}" "Atomic = ${15}" "CondHold = ${16:-1}" "VoidAtStart = ${17:-FALSE}"
