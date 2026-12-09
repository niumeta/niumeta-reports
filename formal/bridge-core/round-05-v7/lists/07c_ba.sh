#!/bin/bash
# remainder of lists/07b_ba.sh (stopped by PID) with a 420 s cap, plus the corrected re-pin negative control (lists/22 merged here)
cd "$(dirname "$0")/.."; export FORCE=1 TMO=420
S=InvConsumeWitnessed,InvBASetsFromWitnessed,InvBAStall,InvUnbond,InvUnbondT,InvUnbondM,InvAnchorAge,InvLatch,InvNoPreOpenExit,InvNoOneWay,InvBootPerCkpt
B="ExitRule=v6 KK=0 CapG=FALSE Lucky=99 NoRelent=TRUE PoolFix=10"
./ba.sh B7n_repinfree InvBASetsFromWitnessed $B Repin=free
./ba.sh B7n_repinfree_forge InvConsumeWitnessed $B Repin=free Forge=1
./ba.sh B7_repin_forge InvConsumeWitnessed,InvBASetsFromWitnessed,InvNoAutoRecover,InvAnchorAge $B Repin=on Forge=1
./ba.sh S7_keyslost_forge1 InvBootPerCkpt,InvBAStall,InvNoPreOpenExit,InvNoOneWay,InvAnchorAge KeysLost=TRUE Forge=1
./ba.sh S7_repin $S,InvNoAutoRecover Lucky=99 NoRelent=TRUE PoolFix=10 Repin=on
./ba.sh S7_forge1_halt20 $S Forge=1 HaltMax=20
./ba.sh S7_lucky1_tb1 $S Lucky=1 TBud=1 TRun=1
echo "$(date +%H:%M:%S) NOTE lists/07c_ba.sh finished" >> results.log
