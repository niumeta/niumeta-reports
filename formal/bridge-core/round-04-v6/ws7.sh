#!/bin/bash
# usage: ws7.sh <name> <Hon set> <Adv set> <T> <MAJ> <Ban> <BindWd> <BindVoid> [invs] [TMAX] [MaxInst] [SignLag] [CountInv]
HERE="$(cd "$(dirname "$0")" && pwd)"
CFGEXTRA="SYMMETRY Sym" "$HERE/gen6.sh" CoreV6WdSet "$1" "${9:-TypeOK,InvNoReplay,InvNoRejoin,InvBanned,InvQuorum},TrackInv,TrackXtra" "" "Hon = $2" "Adv = $3" "T_STOP = $4" "MAJ = $5" "TMAX = ${10:-5}" "TTL = 3" "ISSUE_W = 1" "GRACE = 2" "MaxInst = ${11:-2}" "Ban = $6" "BindWd = \"$7\"" "BindVoid = \"$8\"" "SignLag = ${12:-TRUE}" "CountInv = ${13:-FALSE}"
