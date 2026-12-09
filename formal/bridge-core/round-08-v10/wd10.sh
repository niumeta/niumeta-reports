#!/bin/bash
# usage: wd10.sh (module CoreV8Wd2: + InvNoNewLever2) <name> <N> <T_STOP> <MAJ> <A> <HS> <SPD> <HOLD> <VL> <Rule> <LateRule> <invs> <WdRule> [K=V ...]
#   overrides: AdvWd Fine PreStart CondMax CountRst TLMAX
HERE="$(cd "$(dirname "$0")" && pwd)"; name="$1"; n="$2"; t="$3"; maj="$4"; a="$5"; hs="$6"; spd="$7"; hold="$8"; vl="$9"; rule="${10}"; late="${11}"; invs="${12}"; wr="${13}"; shift 13
declare -A K=([AdvWd]=TRUE [Fine]=FALSE [PreStart]=TRUE [CondMax]=$(( spd + 2 )) [CountRst]=FALSE [TLMAX]=1)
for kv in "$@"; do K[${kv%%=*}]="${kv#*=}"; done
args=(); for k in "${!K[@]}"; do args+=("$k = ${K[$k]}"); done
"$HERE/gen10.sh" CoreV8Wd2 "$name" "$invs,TrackBlk,TrackRst,TrackUf" "" "N = $n" "T_STOP = $t" "MAJ = $maj" "A = $a" "HS = $hs" "SPD = $spd" "HOLD = $hold" "VL = $vl" "Rule = \"$rule\"" "LateRule = \"$late\"" "WdRule = \"$wr\"" "${args[@]}"
