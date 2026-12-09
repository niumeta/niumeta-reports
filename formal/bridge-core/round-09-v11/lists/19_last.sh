#!/bin/bash
# W108r last corrections: D11c_3_d2final_fallback of lists/15 was called without the MCEXTRA that defines PD2 (not run).
cd "$(dirname "$0")/.."; export TMO=600
M1X="PM1 == minLeft >= 17
PD2 == ~xOther"
B="SunH=14 SunE=14 TMAX=84 V10=ALL V11=ALL"
MCEXTRA="$M1X" ./d1y.sh D11c_3_d2final_fallback2 TypeOK,PC1,PD2,InvWriteFresh,InvNoRegress,InvRecoverReach,TrackRec "" $B T0Stay=TRUE Mode={\"d2_final\"}
./d1y.sh D11c_3_d2final_pc1f_noreuse TypeOK,PC1f,PC1 "" $B D2Reuse=FALSE Mode={\"d2_final\"}
./d1y.sh D11c_4_d2final_hold TypeOK,InvRecoverReachHeld,InvHeldWitness,InvNoResurrect,InvDeadClearSafe,InvWriteFresh,InvNoRegress,TrackHeld "" SunH=14 SunE=14 TMAX=84 WitBreak=TRUE V10=ALL V11=ALL Mode={\"d2_final\"}
echo "$(date +%H:%M:%S) NOTE lists/19_last.sh finished" >> results.log
