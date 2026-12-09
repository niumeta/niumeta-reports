#!/bin/bash
# W108r.  C.2 #16 again on a smaller instance (the two-shard runs of lists/06 with G = 3, 2 of 3, n-hat over 2 windows do
# not finish in 420 s): G = 2 (for 183), 2 of 2 (for 7 of 10), n-hat = the last installed n; and the T8_* shapes of
# round 5 / 6 (one shard) on the v11 tier rules.  Serial.
cd "$(dirname "$0")/.."; export TMO=600
QT() { n=$1; inv=$2; pr=$3; shift 3; declare -A K=([G]=2 [M]=2 [K]=2 [NH]=1 [BACK]=7 [SUNE]=8 [TMAX]=6 [NSet]='{3, 10, 262}' [Fast]=FALSE [Act2Lo]=0 [Act2Hi]=99
   [AMAX]=2 [HaltOK]=FALSE [LiftMode]='"v11"' [G2Mode]='"v11"' [EligMode]='"v11"' [TightMode]='"v11"' [PerShard]=TRUE [RegLie]=FALSE [ForgePV]=FALSE [ExitMay]=FALSE)
  for kv in "$@"; do K[${kv%%=*}]="${kv#*=}"; done; a=(); for k in "${!K[@]}"; do a+=("$k = ${K[$k]}"); done
  ./gen11.sh CoreV11Quota "$n" "$inv" "$pr" "${a[@]}"; }
QI=TypeOK,InvCapBound,InvLiftNeedsTwo,InvG2NeedsAll,InvNoColdForNewShard,InvTightenF,InvShardWithinOwnQuota,InvNewShardWaitsG
QT Q11b_two_tiers  TypeOK,InvG2NeedsAll,InvNoColdForNewShard,InvNewShardWaitsG TierMonotone AMAX=0 TMAX=7
QT Q11b_two_money  $QI TierMonotone,LiftOnce
QT Q11b_two_money_a1 $QI TierMonotone,LiftOnce AMAX=1 TMAX=7
QT Q11b_two_exit   $QI TierMonotone,LiftOnce ExitMay=TRUE AMAX=1
QT Q11b_two_reglie TypeOK,InvCapBound,InvLiftNeedsTwo,InvG2NeedsAll,InvNoColdForNewShard "" RegLie=TRUE AMAX=1
QT Q11b_two_forgepv TypeOK,InvCapBound,InvLiftNeedsTwo "" ForgePV=TRUE AMAX=1 TMAX=5
QT Q11b_two_backstop $QI TierMonotone BACK=3 SUNE=4 AMAX=1
QT Q11bp_lift ProbeNoLift ""
QT Q11bp_bal_after_lift ProbeBalLe5 ""
QT Q11bp_newopen ProbeNoNewOpen "" AMAX=0 TMAX=7
QT Q11bp_newwait_tight ProbeNewShardWaitsG1 "" AMAX=0 TMAX=7
QT Q11bn_g2_self TypeOK,InvG2NeedsAll "" AMAX=0 'G2Mode="self"'
QT Q11bn_elig_always TypeOK,InvNoColdForNewShard "" AMAX=0 'EligMode="always"' TMAX=7
QT Q11bo_no_pershard TypeOK,InvShardWithinOwnQuota "" PerShard=FALSE
QT Q11bo_reglie_lifts_without_g2 ProbeNoLift "" RegLie=TRUE AMAX=0 TMAX=2
# T8_* shapes (one shard): multi = the two-shard runs above; fast chain; 7 of 10 with n in {9, 20}; 5 of 7 with n in {3, 20, 262}
S1="Act2Lo=99"
QT Q11_t8_fastchain $QI TierMonotone $S1 G=3 M=3 K=2 NH=2 BACK=9 SUNE=10 TMAX=10 Fast=TRUE
QT Q11_t8_fastchain_halt $QI TierMonotone $S1 G=3 M=3 K=2 NH=2 BACK=9 SUNE=10 TMAX=9 Fast=TRUE HaltOK=TRUE
QT Q11_t8_k7m10_n2 $QI TierMonotone $S1 G=3 M=10 K=7 NH=7 BACK=15 SUNE=16 TMAX=16 'NSet={9, 20}' AMAX=1
QT Q11_t8_k5m7_n3  $QI TierMonotone $S1 G=3 M=7 K=5 NH=4 BACK=9 SUNE=10 TMAX=10 'NSet={3, 20, 262}' AMAX=1
echo "$(date +%H:%M:%S) NOTE lists/09_c2_quota_b.sh finished" >> results.log
