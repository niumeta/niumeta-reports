#!/bin/bash
# C.2 #11 (graduation counter) and #12 (deposit gate, three branches): CoreV9Grad, scaled constants.  Serial, <= 420 s each.
cd "$(dirname "$0")/.."; export TMO=420
ALL=TypeOK,InvGradNeedsRun,InvNoClockGrad,InvGradCross,InvDepositPostGrad,InvNoRestart,InvBackstopDepositOnly,InvNoColdForNewShard
SAFE=TypeOK,InvGradNeedsRun,InvNoClockGrad,InvDepositPostGrad,InvNoRestart,InvBackstopDepositOnly,InvNoColdForNewShard
./gr9.sh Gr9_base          $ALL InvGradMonotone
./gr9.sh Gr9_sune_first    $ALL InvGradMonotone SUNE=7
./gr9.sh Gr9_height_first  $ALL InvGradMonotone BACK=7 SUNE=12
./gr9.sh Gr9_newshard      $ALL InvGradMonotone Elig=FALSE
./gr9.sh Gr9_g5_m5k4       $ALL InvGradMonotone G=5 M=5 K=4 BACK=10 SUNE=12 TMAX=15 'NSet={9, 262}'
./gr9.sh Gr9_forgedbit     $SAFE InvGradMonotone ForgePV=TRUE
# negative controls
./gr9.sh Gr9n_kofm         TypeOK,InvGradNeedsRun "" 'GradMode="kofm"'
./gr9.sh Gr9n_noreset      TypeOK,InvGradNeedsRun "" 'GradMode="noreset"'
./gr9.sh Gr9n_clock        TypeOK,InvNoClockGrad "" 'GradMode="clock"'
./gr9.sh Gr9n_nolastbad    TypeOK,InvGradCross "" 'CrossMode="nolastbad"'
./gr9.sh Gr9n_restart      TypeOK,InvDepositPostGrad "" 'GateMut="restart"'
./gr9.sh Gr9n_restart2     TypeOK,InvNoRestart "" 'GateMut="restart"'
./gr9.sh Gr9n_bspay        TypeOK,InvBackstopDepositOnly "" 'GateMut="bsPay"'
./gr9.sh Gr9n_eligalways   TypeOK,InvNoColdForNewShard "" Elig=FALSE 'GateMut="eligAlways"'
./gr9.sh Gr9n_forged_cross TypeOK,InvGradCross "" ForgePV=TRUE
# reachability probes (a violation = the state is reachable) and the added property
./gr9.sh Gr9p_grad         ProbeNoGrad ""
./gr9.sh Gr9p_newshard_grad ProbeNoGrad "" Elig=FALSE
./gr9.sh Gr9p_lategrad_dep ProbeNoLateGradDeposit "" BACK=5 SUNE=6
./gr9.sh Gr9p_lagdep       ProbeNoLagDeposit ""
./gr9.sh Gr9x_flip_laterbad InvFlipNotBlockedByLaterBad ""
./gr9.sh Gr9x_flip_laterbad_newshard InvFlipNotBlockedByLaterBad "" Elig=FALSE
echo "$(date +%H:%M:%S) NOTE lists/04_c2_grad.sh finished" >> results.log
