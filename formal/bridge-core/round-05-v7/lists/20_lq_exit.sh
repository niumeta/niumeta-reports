#!/bin/bash
# C.5 #27: exit timing past the fences, witness one window late: with (d2) (L7x_out140_fl0_d4: depth 84) against the v6 switches
# (round 4 L32_out140_fl0_d4: depth 77)
cd "$(dirname "$0")/.."; export FORCE=1 TMO=300 EXTRA=
./lq7.sh R7_L32_out140_fl0_d4 InvNoExit OutMax=140 Delay=4 FenceD2=0
./lq7.sh R7_L32_out140_fl0 InvNoExit OutMax=140 FenceD2=0
./lq7.sh L7x_out140_fl1_d4 InvNoExit OutMax=140 Delay=4 Flood=1
echo "$(date +%H:%M:%S) NOTE lists/20_lq_exit.sh finished" >> results.log
