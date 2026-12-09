#!/bin/bash
# C.1 #3 / #5 residual, measured against the HONEST-ALONE baseline (LateRule "voidable": a trace is excused only if the reason
# itself lasted >= GRACE - HOLD): where exactly does a merged attacker still add a trace under the v7 rules?
cd "$(dirname "$0")/.."; export FORCE=1 TMO=600
for a in 44 64; do
  ./wd.sh W7r_V7_n129_a${a}_vl1_base_noprestart 129 44 65 $a 44 24 1 1 V7 voidable TypeOK,InvNoNewLever TRUE FALSE FALSE
  ./wd.sh W7r_V7_n129_a${a}_vl1_base_prestart 129 44 65 $a 44 24 1 1 V7 voidable TypeOK,InvNoNewLever TRUE FALSE TRUE
  ./wd.sh W7r_V7_n129_a${a}_vl2_base_noprestart 129 44 65 $a 44 24 1 2 V7 voidable TypeOK,InvNoNewLever TRUE FALSE FALSE
done
./wd.sh W7r_V7_n129_a44_h2_vl2_base_noprestart 129 44 65 44 44 24 2 2 V7 voidable TypeOK,InvNoNewLever TRUE FALSE FALSE
./wd.sh W7r_V7_n129_a1_vl6_base 129 44 65 1 44 24 1 6 V7 voidable TypeOK,InvNoNewLever TRUE FALSE TRUE
echo "$(date +%H:%M:%S) NOTE lists/12_wd_extra.sh finished" >> results.log
