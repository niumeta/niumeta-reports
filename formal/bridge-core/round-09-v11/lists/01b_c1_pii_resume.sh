#!/bin/bash
# resume (W108r) of lists/01_c1_pii.sh from the run that was interrupted at 01:43 (D11_2_pii2_ns_lt_isolated_e9); same commands
# NiuMeta header time, "<=" / "<").  CoreV11D1Auth, V10 = ALLP, V11 = ALL unless stated.  Serial.
cd "$(dirname "$0")/.."; export TMO=1800
C="SunH=14 SunE=14 TMAX=84 Cap129=TRUE"; FN1='FN={129}'; ISO="D2Closed=FALSE"
NOPGEN='V11={"pii2", "xhead", "d2x", "hold", "apx"}'; NOPII2='V11={"pgen", "xhead", "d2x", "hold", "apx"}'
I1=TypeOK,InvDevReach,InvNoAdvClear,InvDeadClearSafe,InvNoResurrect,TrackDev
I2=TypeOK,InvDevReach,InvNoFalseDev,InvDevProposable,InvNoAdvClear,InvDeadClearSafe,TrackDev
NEVER='PNeverProp == ~(devT0 >= 0 /\ now >= devT0 + 60 /\ slot.kind = "none")'
./d1y.sh D11_2_pii2_ns_lt_isolated_e9 TypeOK,InvDevReach,InvNoFalseDev,TrackDev "" $C "$FN1" V10=ALLP V11=ALL $ISO 'ELEN={9}' DEVB=29 'TS="nonstrict"' 'CMP="lt"'
# ---- #2 "honest 129 epoch leads": pure-signature rotation at the boundary, maturity delay 1..3 d, no adversary
H="SunH=21 SunE=21 TMAX=56"
for tp in 1 2 3; do
  ./d1y.sh D11_2_lead_strict_le_tp$tp TypeOK,InvNoFalseDev "" $H V10=ALLP V11=ALL TP=$tp 'ELEN={7, 9}'
  ./d1y.sh D11_2_lead_ns_lt_tp$tp     TypeOK,InvNoFalseDev "" $H V10=ALLP V11=ALL TP=$tp 'ELEN={7, 9}' 'TS="nonstrict"' 'CMP="lt"'
  ./d1y.sh D11x_2_lead_ns_le_tp$tp    TypeOK,InvNoFalseDev "" $H V10=ALLP V11=ALL TP=$tp 'ELEN={7, 9}' 'TS="nonstrict"'
done
# ---- #2 negative
MCEXTRA="$NEVER" ./d1y.sh D11n_2_nopii2_never PNeverProp "" $C "$FN1" V10=ALLP "$NOPII2" $ISO 'ELEN={9}' TMAX=105
./d1y.sh D11n_2_nopii2_devreach TypeOK,InvDevReach "" $C "$FN1" V10=ALLP "$NOPII2" $ISO 'ELEN={9}' DEVB=27
./d1y.sh D11n_2_notime_lead TypeOK,InvNoFalseDev "" $H V10=ALLP V11=ALL 'ELEN={7, 9}' 'Mode={"pii2_notime"}'
./d1y.sh D11n_2_rev_lead    TypeOK,InvNoFalseDev "" $H V10=ALLP V11=ALL 'ELEN={7, 9}' 'Mode={"pii2_rev"}'
# real epoch length {7, 8, 9} (bounded if it does not finish)
./d1y.sh D11_2_pii2_isolated_e789 $I2 "" $C "$FN1" V10=ALLP V11=ALL $ISO 'ELEN={7, 8, 9}' DEVB=27 TMAX=70
echo "$(date +%H:%M:%S) NOTE lists/01b_c1_pii_resume.sh finished" >> results.log
