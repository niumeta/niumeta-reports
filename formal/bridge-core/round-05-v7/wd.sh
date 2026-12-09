#!/bin/bash
# usage: wd.sh <name> <N> <T_STOP> <MAJ> <A> <HS> <SPD> <HOLD> <VL> <Rule> <LateRule> <invs> [AdvWd] [Fine] [PreStart] [CondMax] [CountRst]
HERE="$(cd "$(dirname "$0")" && pwd)"
"$HERE/gen7.sh" CoreV7Wd "$1" "${12},TrackBlk,TrackRst,TrackUf" "" "N = $2" "T_STOP = $3" "MAJ = $4" "A = $5" "HS = $6" "SPD = $7" "HOLD = $8" "VL = $9" "Rule = \"${10}\"" "LateRule = \"${11}\"" "AdvWd = ${13:-TRUE}" "Fine = ${14:-FALSE}" "PreStart = ${15:-TRUE}" "CondMax = ${16:-$(( $7 + 2 ))}" "CountRst = ${17:-FALSE}"
