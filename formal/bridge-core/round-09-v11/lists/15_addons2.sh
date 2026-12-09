#!/bin/bash
# W108r add-ons 2 (C.1 #3): where does the extra day after a voided veto come from (O9-3)?
# (a) the tighter bound of appendix C.1 #3 as a property -> shortest trace; (b) the CANDIDATE node rule "the honest D2 signs
# the FINAL head record" (Mode d2_final; NOT the text): the measured recovery times and PC1 / PD2 again.
cd "$(dirname "$0")/.."; export TMO=900
MONO="Mono == w' >= w"
M1X="PM1 == minLeft >= 17
PD2 == ~xOther
PB23 == t0 >= 0 => now <= t0 + 23 + (VK - vleft) * (3 + VLAT)"
V="SunH=14 SunE=14 TMAX=98 WitBreak=TRUE V10=ALL V11=ALL"
I3=TypeOK,PM1h,PC1,PD2,InvRecoverReachVeto,InvWriteFresh,InvNoRegress,TrackRec,TrackLeftH
MCEXTRA="$MONO
$M1X" CFGEXTRA="ACTION_CONSTRAINT Mono" ./d1y.sh D11o_3_veto2_lat0_bound23 PB23 "" $V VK=2 VLAT=0
for kl in "2 0" "3 0" "3 1"; do set -- $kl
MCEXTRA="$MONO
$M1X" CFGEXTRA="ACTION_CONSTRAINT Mono" ./d1y.sh D11c_3_d2final_veto$1_lat$2_mono $I3 "" $V VK=$1 VLAT=$2 Mode={\"d2_final\"}
done
MCEXTRA="$MONO
$M1X" CFGEXTRA="ACTION_CONSTRAINT Mono" ./d1y.sh D11c_3_d2final_veto2_lat0_bound23 TypeOK,PB23 "" $V VK=2 VLAT=0 Mode={\"d2_final\"}
./d1y.sh D11c_3_d2final_fallback TypeOK,PC1,PD2,InvWriteFresh,InvNoRegress,InvRecoverReach,TrackRec "" SunH=14 SunE=14 TMAX=84 V10=ALL V11=ALL T0Stay=TRUE Mode={\"d2_final\"}
echo "$(date +%H:%M:%S) NOTE lists/15_addons2.sh finished" >> results.log
