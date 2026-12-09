#!/bin/bash
# C.7 #36 - #39, #41, #45 and C.3 #18: tiers, k-of-m counters, sunset, run-off (CoreV7Tier; scaled: 3-of-4 windows, n-hat over 2 sets,
# sunset on day 6, exit line 4 days)
cd "$(dirname "$0")/.."; export FORCE=1 TMO=900
ALL=InvSunsetNoExtend,InvSunsetEitherFirst,InvNoDepAfterHeight,InvTierDeterministic,InvOpenKofM,InvRunoffExitReachable,InvNoOneWay,InvNoG2Single
# negative controls
./tier.sh T7n_consec InvOpenKofM "" CountMode=consec
./tier.sh T7n_sigrate InvOpenKofM "" CountMode=sigrate
./tier.sh T7n_sigrate_live InvOpenLive "" CountMode=sigrate SkipBud=0 HaltOK=FALSE 'NSet={20}' SUN=9
./tier.sh T7n_heightonly InvSunsetEitherFirst "" SunsetMode=height
./tier.sh T7n_govextend InvSunsetNoExtend "" Mut=GovExtend
./tier.sh T7n_govset InvTierDeterministic "" Mut=GovSet
./tier.sh T7n_fskip InvTierDeterministic "" Mut=FSkip
./tier.sh T7n_degradeback "" TierMonotone Mut=DegradeBack
./tier.sh T7n_degradeback_det InvTierDeterministic "" Mut=DegradeBack
./tier.sh T7n_runoffstopspay InvRunoffExitReachable "" Mut=RunoffStopsPay
# reachability probes (each must be "violated")
./tier.sh T7p_cold ProbeNoCold ""
./tier.sh T7p_g1 ProbeNoG1 ""
./tier.sh T7p_g2 ProbeNoG2 "" MultiShard=TRUE
./tier.sh T7p_runoff ProbeNoRunoff ""
./tier.sh T7p_runoff_cleared ProbeNoRunoffCleared ""
./tier.sh T7p_exit ProbeNoExit ""
# v7
./tier.sh T7_base $ALL TierMonotone
./tier.sh T7_multi $ALL TierMonotone MultiShard=TRUE
./tier.sh T7_live InvOpenLive,$ALL TierMonotone SkipBud=0 HaltOK=FALSE 'NSet={20}' SUN=9
./tier.sh T7_live262 InvOpenLive,$ALL TierMonotone SkipBud=0 HaltOK=FALSE 'NSet={20, 262}' SUN=9
./tier.sh T7o_fastchain InvNoDepAfterHeight "" FastChain=TRUE
./tier.sh T7_skip1 $ALL TierMonotone SkipBud=1
# real window counts (7-of-10, n-hat over 7 sets), fewer n levels; capped
export TMO=1500
./tier.sh T7_k7m10_n2 $ALL TierMonotone M=10 K=7 NH=7 SUN=16 'NSet={9, 20}' HaltOK=FALSE
./tier.sh T7_k7m10_n3_halt $ALL TierMonotone M=10 K=7 NH=7 SUN=16 'NSet={3, 20, 262}' SkipBud=3
echo "$(date +%H:%M:%S) NOTE lists/05_tier.sh finished" >> results.log
