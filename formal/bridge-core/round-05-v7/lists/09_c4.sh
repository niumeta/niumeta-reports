#!/bin/bash
# priority-1 tail (C.1 #6, lists/J7b.txt), then C.4 #26 (L30, CoreV6LQ), #20 - #23, then the round-2 leftovers of #24 (capped)
cd "$(dirname "$0")/.."; export FORCE=1
TMO=900 ./batch7.sh lists/J7b.txt
TMO=900 EXTRA= ./lq7.sh L30_D1_d4 InvServe GateL=FALSE Adv='"D1"' Flood=1 Delay=4
TMO=900 EXTRA= ./lq7.sh L30_D2_d2 InvServe GateL=FALSE Adv='"D2"' Flood=1
TMO=1200 ./batch7.sh lists/C4a.txt
TMO=500 ./batch7.sh lists/C4a2.txt
TMO=150 ./batch7.sh lists/C4b.txt
echo "$(date +%H:%M:%S) NOTE lists/09_c4.sh finished" >> results.log
