#!/bin/bash
# W108r.  C.2 #11 again with a longer limit / smaller instances: lists/07 ran CoreV11Grad at 420 s and the v11 cross-check
# (three more registry variables; with ForgePV the forged grad_height multiplies the branching) did not finish there.
cd "$(dirname "$0")/.."; export TMO=1500
ALL=TypeOK,InvGradNeedsRun,InvNoClockGrad,InvDepositPostGrad,InvNoRestart,InvBackstopDepositOnly,InvNoColdForNewShard,InvFlipNotBlockedByLaterBad
X11=CrossMode=\"v11\"
./gr11.sh Gr11b_base $ALL InvGradMonotone "$X11"
./gr11.sh Gr11b_newshard $ALL InvGradMonotone "$X11" Elig=FALSE
F="TrackBad=TRUE ForgePV=TRUE"
./gr11.sh Gr11b_forged_t9  TypeOK,InvForgedFlipCleanG11,InvForgedSegCovered "" "$X11" $F TMAX=9 SUNE=8 BACK=7 NSet={9,262}
./gr11.sh Gr11b_forged_t10 TypeOK,InvForgedFlipCleanG11,InvForgedSegCovered "" "$X11" $F TMAX=10 SUNE=9 BACK=8 NSet={9,262}
echo "$(date +%H:%M:%S) NOTE lists/11_grad_b.sh finished" >> results.log
