#!/bin/bash
# C.3 #16 / C.5 #27 #28 at 12 h steps: CoreV7LQ = CoreV6LQ + (d2).  FenceD2 = 0 must reproduce the round-4 boundaries.
cd "$(dirname "$0")/.."; export FORCE=1 TMO=600 EXTRA=
# regression (v6): recoverable 49 / not 50 (witness on time), 48 / 49 (one window late)
./lq7.sh R7_L29_out49_fl0_d2 InvNoExit,InvNoDoom FenceD2=0 Delay=2 OutMax=49
./lq7.sh R7_L29_out50_fl0_d2 InvNoExit,InvNoDoom FenceD2=0 Delay=2 OutMax=50
./lq7.sh R7_L29_out48_fl0_d4 InvNoExit,InvNoDoom FenceD2=0 Delay=4 OutMax=48
./lq7.sh R7_L29_out49_fl0_d4 InvNoExit,InvNoDoom FenceD2=0 Delay=4 OutMax=49
# v7 (d2 on): long halt, with / without flooding, witness on time / one window late
for d in 2 4; do for f in 0 1; do for o in 41 42 43 44 45 46 47 48 49 50; do
  ./lq7.sh L7_out${o}_fl${f}_d${d} InvNoExit,InvNoDoom Delay=$d Flood=$f OutMax=$o
done; done; done
# prover outage (Ethereum side)
for f in 0 1; do for o in 54 55 56 57 66 67 68 69 70; do ./lq7.sh L7_eth${o}_fl${f} InvNoDoom Flood=$f EthOutMax=$o; done; done
# past the fences: when is the exit entered
./lq7.sh L7x_out140_fl0 InvNoExit OutMax=140
./lq7.sh L7x_out140_fl1 InvNoExit Flood=1 OutMax=140
./lq7.sh L7x_out140_fl0_d4 InvNoExit OutMax=140 Delay=4
./lq7.sh L7x_eth140_fl0 InvNoExit EthOutMax=140
./lq7.sh L7x_eth140_fl1 InvNoExit Flood=1 EthOutMax=140
echo "$(date +%H:%M:%S) NOTE lists/11_lq.sh finished" >> results.log
