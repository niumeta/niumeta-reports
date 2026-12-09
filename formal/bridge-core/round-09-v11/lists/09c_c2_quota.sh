#!/bin/bash
# W108r.  C.2 #16, third sizing: lists/09 (G = 2, 2 of 2, n in {3, 10, 262}) still left the two-shard runs WITH the ledger
# unfinished at 600 s (the model generates about 5 M states a minute).  Here n in {10, 262} for the two-shard ledger runs
# (an entry that is not installed still exists: inst = FALSE), limit 1200 s; the probes / negative controls of lists/06
# stand.  T8_* shapes on one shard as planned in lists/09.
cd "$(dirname "$0")/.."; export TMO=1200
QT() { n=$1; inv=$2; pr=$3; shift 3; declare -A K=([G]=2 [M]=2 [K]=2 [NH]=1 [BACK]=7 [SUNE]=8 [TMAX]=6 [NSet]="{10, 262}" [Fast]=FALSE [Act2Lo]=0 [Act2Hi]=99
   [AMAX]=2 [HaltOK]=FALSE [LiftMode]=\"v11\" [G2Mode]=\"v11\" [EligMode]=\"v11\" [TightMode]=\"v11\" [PerShard]=TRUE [RegLie]=FALSE [ForgePV]=FALSE [ExitMay]=FALSE)
  for kv in "$@"; do K[${kv%%=*}]="${kv#*=}"; done; a=(); for k in "${!K[@]}"; do a+=("$k = ${K[$k]}"); done
  ./gen11.sh CoreV11Quota "$n" "$inv" "$pr" "${a[@]}"; }
QI=TypeOK,InvCapBound,InvLiftNeedsTwo,InvG2NeedsAll,InvNoColdForNewShard,InvTightenF,InvShardWithinOwnQuota,InvNewShardWaitsG
QT Q11c_two_money  $QI TierMonotone,LiftOnce
QT Q11c_two_exit   $QI TierMonotone,LiftOnce ExitMay=TRUE AMAX=1
QT Q11c_two_reglie TypeOK,InvCapBound,InvLiftNeedsTwo,InvG2NeedsAll,InvNoColdForNewShard "" RegLie=TRUE AMAX=1
QT Q11c_two_forgepv TypeOK,InvCapBound,InvLiftNeedsTwo "" ForgePV=TRUE AMAX=1 TMAX=5
QT Q11c_two_backstop $QI TierMonotone BACK=3 SUNE=4 AMAX=1
TMO=300 QT Q11cp_bal_after_lift ProbeBalLe5 ""
TMO=300 QT Q11co_reglie_lifts_without_g2 ProbeNoLift "" RegLie=TRUE AMAX=0 TMAX=2
S1="Act2Lo=99"
TMO=600 QT Q11_t8_fastchain $QI TierMonotone $S1 G=3 M=3 K=2 NH=2 BACK=9 SUNE=10 TMAX=10 Fast=TRUE "NSet={3, 10, 262}"
TMO=600 QT Q11_t8_k7m10_n2 $QI TierMonotone $S1 G=3 M=10 K=7 NH=7 BACK=15 SUNE=16 TMAX=16 "NSet={9, 20}" AMAX=1
TMO=600 QT Q11_t8_k5m7_n3  $QI TierMonotone $S1 G=3 M=7 K=5 NH=4 BACK=9 SUNE=10 TMAX=10 "NSet={3, 20, 262}" AMAX=1
echo "$(date +%H:%M:%S) NOTE lists/09c_c2_quota.sh finished" >> results.log
