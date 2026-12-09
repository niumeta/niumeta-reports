#!/bin/bash
# C.2 #26 boundary, second pass: in CoreV8BA the proposal step sees pv = stall + 1 and the time lock elapses 22 steps after
# the proposal state (one-day rounding), so RpAt = 17 / 18 of 04_p2.sh already miss the 39 d execution line.
cd "$(dirname "$0")/.."; export TMO=600
A="ExitRule=v6 KK=0 CapG=FALSE"
for at in 10 15 16; do ./ba8.sh B8_repin_at$at InvNoExit,InvUnbondM,InvAnchorAge $A Lucky=99 NoRelent=TRUE PoolFix=1 Repin=on RpAt=$at; done
./ba8.sh B8_repin_at15_lag1 InvNoExit,InvUnbondM $A Lucky=99 NoRelent=TRUE PoolFix=1 Repin=on RpAt=15 RpLag=1
./ba8.sh B8_repin_at15_lag2 InvNoExit $A Lucky=99 NoRelent=TRUE PoolFix=1 Repin=on RpAt=15 RpLag=2
./ba8.sh B8_repin_at9_lag8 InvNoExit,InvUnbondM $A Lucky=99 NoRelent=TRUE PoolFix=1 Repin=on RpAt=9 RpLag=8
./ba8.sh B8n_repin_at20_noage InvUnbondM $A Lucky=99 NoRelent=TRUE PoolFix=1 Repin=on RpAt=20 RpPropMax=99 RpExecMax=99
echo "$(date +%H:%M:%S) NOTE lists/10_repinage.sh finished" >> results.log
