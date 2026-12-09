#!/bin/bash
# last corrections.  (1) the "clear" mutation of the latch shows only when the universe may shrink (lists/09: L10n_b_clearable
# ran without ShrinkMay and could not break the run).  (2) "no lastBadW check at all" with a forged graduation bit: the forged
# grad_height must be a free choice in this mode too (CoreV10Grad patched: fgh for every CrossMode but "v9"); lists/09's
# Gr10n_nolastbad_forged_seg had W_g fixed to 0 (empty segment) and is superseded.
cd "$(dirname "$0")/.."; export TMO=420
L() { n=$1; inv=$2; pr=$3; shift 3; declare -A K=([F0]=4 [LN]=8 [RUN]=2 [HMAX]=6 [AMAX]=3 [CapOn]=TRUE [DIV]=16 [TMAX]=10 [AdvE]=FALSE
   [LatchMode]='"v10"' [InheritMode]='"both"' [PreConf]='"stop"' [ShrinkMay]=FALSE [OffMay]=TRUE [ReplMay]=TRUE)
  for kv in "$@"; do K[${kv%%=*}]="${kv#*=}"; done; a=(); for k in "${!K[@]}"; do a+=("$k = ${K[$k]}"); done
  ./gen10.sh CoreV10Latch "$n" "$inv" "$pr" "${a[@]}"; }
L L10n_c_clearable TypeOK InvLatchMonotone 'LatchMode="clear"' ShrinkMay=TRUE
./gr10.sh Gr10n_nolastbad_forged_seg2 TypeOK,InvGradCrossSeg "" 'CrossMode="nolastbad"' TrackBad=TRUE ForgePV=TRUE
./gr10.sh Gr10r2_base TypeOK,InvGradNeedsRun,InvNoClockGrad,InvGradCross,InvDepositPostGrad,InvNoRestart,InvBackstopDepositOnly,InvNoColdForNewShard InvGradMonotone
echo "$(date +%H:%M:%S) NOTE lists/12_last.sh finished" >> results.log
