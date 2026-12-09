#!/bin/bash
# W108r: C.2 #11, honest PV, all round-7 / round-8 properties on a shorter horizon (12 windows instead of 14), in case the
# 14-window runs of lists/11b do not finish in 900 s
cd "$(dirname "$0")/.."; export TMO=900
ALL=TypeOK,InvGradNeedsRun,InvNoClockGrad,InvDepositPostGrad,InvNoRestart,InvBackstopDepositOnly,InvNoColdForNewShard,InvFlipNotBlockedByLaterBad
./gr11.sh Gr11c_base_t12 $ALL InvGradMonotone CrossMode=\"v11\" TMAX=12 SUNE=10 BACK=8
./gr11.sh Gr11c_newshard_t12 $ALL InvGradMonotone CrossMode=\"v11\" Elig=FALSE TMAX=12 SUNE=10 BACK=8
echo "$(date +%H:%M:%S) NOTE lists/23_grad_c.sh finished" >> results.log
