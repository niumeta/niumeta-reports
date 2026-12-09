#!/bin/bash
# L-5: where does (d2) bind before the set validity?  Witness 1.5 / 2 days late (Delay 5 / 6), with and without (d2)
cd "$(dirname "$0")/.."; export FORCE=1 TMO=300 EXTRA=
for d in 5 6; do for o in 43 44 45 46 47 48; do
  ./lq7.sh L7_out${o}_fl0_d${d} InvNoExit,InvNoDoom Delay=$d OutMax=$o
  ./lq7.sh L7n_out${o}_fl0_d${d}_nod2 InvNoExit,InvNoDoom Delay=$d OutMax=$o FenceD2=0
done; done
echo "$(date +%H:%M:%S) NOTE lists/19_lq_late.sh finished" >> results.log
