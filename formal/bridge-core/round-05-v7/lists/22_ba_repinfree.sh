#!/bin/bash
# C.3 #13 negative control "the action body may carry any set digest", done properly.  In lists/07b_ba.sh B7n_repinfree showed
# no violation: the forger's set witnesses the pending TRUE entries and is replaced by the set of the last matured entry within
# the same step, so no state ever shows it, and without forged entries nothing false is consumed.  Here: (a) the module flags a
# pinned set that is not the recomputed one (badSet), (b) with one forged advance the forger's set makes it mature.
cd "$(dirname "$0")/.."; export FORCE=1 TMO=600
B="ExitRule=v6 KK=0 CapG=FALSE Lucky=99 NoRelent=TRUE PoolFix=10"
./ba.sh B7n_repinfree InvBASetsFromWitnessed $B Repin=free
./ba.sh B7n_repinfree_forge InvConsumeWitnessed $B Repin=free Forge=1
./ba.sh B7_repin_forge InvConsumeWitnessed,InvBASetsFromWitnessed,InvNoAutoRecover,InvAnchorAge $B Repin=on Forge=1
echo "$(date +%H:%M:%S) NOTE lists/22_ba_repinfree.sh finished" >> results.log
