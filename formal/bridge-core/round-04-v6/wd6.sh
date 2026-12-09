#!/bin/bash
# usage: wd6.sh <N> <T_STOP> <MAJ> <A> <HS> <Rule> [invs] [HoldMax] [VL] [AdvWd] [Fine] [HonBatch] [suffix]
HERE="$(cd "$(dirname "$0")" && pwd)"
n=$1; t=$2; m=$3; a=$4; hs=$5; r=$6; invs="${7:-TypeOK,InvBrake,InvRelease,InvOnce}"; hm="${8:-10}"; vl="${9:-0}"; aw="${10:-TRUE}"; fi="${11:-FALSE}"; hb="${12:-FALSE}"
"$HERE/gen6.sh" CoreV6Wd "W6_${r}_n${n}_a${a}_hs${hs}${13:-}" "$invs,TrackHold,TrackBlk,TrackChg" "" "N = $n" "T_STOP = $t" "MAJ = $m" "A = $a" "HS = $hs" "Rule = \"$r\"" "TailOn = TRUE" "HoldMax = $hm" "VL = $vl" "AdvWd = $aw" "Fine = $fi" "HonBatch = $hb" "Quick = ${14:-FALSE}" "CondOnce = ${15:-FALSE}" "CountChg = ${16:-FALSE}"
