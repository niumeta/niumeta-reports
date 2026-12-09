#!/bin/bash
# usage: wd.sh <N> <T_STOP> <MAJ> <A> <HS> <Rule> [invs] [TailOn] [HoldMax]
HERE="$(cd "$(dirname "$0")" && pwd)"
n=$1; t=$2; m=$3; a=$4; hs=$5; r=$6; invs="${7:-InvBrake,InvRelease}"; tl="${8:-TRUE}"; hm="${9:-10}"
WORKERS=2 "$HERE/gen5.sh" CoreV5Wd "W_${r}_n${n}_a${a}_hs${hs}${10:-}" "$invs" "" "N = $n" "T_STOP = $t" "MAJ = $m" "A = $a" "HS = $hs" "Rule = \"$r\"" "TailOn = $tl" "HoldMax = $hm"
