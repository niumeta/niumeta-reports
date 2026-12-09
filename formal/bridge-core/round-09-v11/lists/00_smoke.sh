#!/bin/bash
# round 9 smoke: CoreV11D1Auth with V11 = {} against CoreV10D1Auth (same distinct states), and a first V11 = ALL run
cd "$(dirname "$0")/.."; export TMO=420
./d1x.sh D11v_H2a_control_honest TypeOK,InvAuthHardCap "" SunH=35 SunE=35
./d1y.sh D11r_H2a_control_honest TypeOK,InvAuthHardCap "" SunH=35 SunE=35
./d1y.sh D11r_text_prem TypeOK,InvRecoverReachP,InvRecoverTwoDomain,InvRecoverNoDisplace "" SunH=14 SunE=14 TMAX=84 WitBreak=TRUE
./d1y.sh D11s_13_text TypeOK,InvRecoverReach,InvDeadClearSafe,InvNoResurrect,InvWriteFresh,InvNoRegress,TrackRec,InvRecoverReachHeld,InvHeldWitness,PC1,TrackHeld "" SunH=14 SunE=14 TMAX=84 WitBreak=TRUE V10=ALL V11=ALL T0Stay=TRUE
echo "$(date +%H:%M:%S) NOTE lists/00_smoke.sh finished" >> results.log
