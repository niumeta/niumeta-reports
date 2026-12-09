#!/bin/bash
# C.1 #3 / #4 with one-seat joins / leaves at 1 h steps (the v7 runs are small: a stop with a false reason lives <= LAT + 1 steps)
cd "$(dirname "$0")/.."; export FORCE=1 TMO=900
INV=TypeOK,InvNoNewLever,InvBrake,InvRelease,InvOnce,InvNoReset
for a in 44 64; do for vl in 1 6; do
  ./wd.sh W7_V7_n129_a${a}_h1_vl${vl}_fine 129 44 65 $a 44 24 1 $vl V7 since $INV TRUE TRUE TRUE 26 TRUE
done; done
./wd.sh W7_V7_n385_a192_h1_vl1_fine 385 129 193 192 129 24 1 1 V7 since $INV TRUE TRUE TRUE 26 TRUE
./wd.sh W7_V7_n21_a10_h1_vl1_fine 21 8 11 10 8 24 1 1 V7 since $INV TRUE TRUE TRUE 26 TRUE
./wd.sh W7_SEQ2_n129_a64_h1_vl1_fine 129 44 65 64 44 24 1 1 SEQ2 since $INV TRUE TRUE TRUE 26 TRUE
echo "$(date +%H:%M:%S) NOTE lists/13_wd_fine.sh finished" >> results.log
