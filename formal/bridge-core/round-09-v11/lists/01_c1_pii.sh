#!/bin/bash
# C.1 #1 (P-ii dead test = provGen + execution check) and #2 (second branch of the P-ii precondition; strict / non-strict
# NiuMeta header time, "<=" / "<").  CoreV11D1Auth, V10 = ALLP, V11 = ALL unless stated.  Serial.
cd "$(dirname "$0")/.."; export TMO=1800
C="SunH=14 SunE=14 TMAX=84 Cap129=TRUE"; FN1='FN={129}'; ISO="D2Closed=FALSE"
NOPGEN='V11={"pii2", "xhead", "d2x", "hold", "apx"}'; NOPII2='V11={"pgen", "xhead", "d2x", "hold", "apx"}'
I1=TypeOK,InvDevReach,InvNoAdvClear,InvDeadClearSafe,InvNoResurrect,TrackDev
# ---- #1 positive (configs of TLA-8 D10x_R10H1a_cancel_live_pii / _deadsafe / _xhash / _isolated)
./d1y.sh D11_1_pgen_isolated      $I1 "" $C "$FN1" V10=ALLP V11=ALL $ISO
./d1y.sh D11_1_pgen_cancel_live   $I1 "" $C "$FN1" V10=ALLP V11=ALL
./d1y.sh D11_1_pgen_isolated_fn   $I1 "" $C 'FN={10, 129}' V10=ALLP V11=ALL $ISO
# ---- #1 negative
./d1y.sh D11n_1_recHash_cancel_live TypeOK,InvDevReach "" $C "$FN1" V10=ALLP "$NOPGEN"
./d1y.sh D11n_1_recHash_advclear    TypeOK,InvNoAdvClear "" $C "$FN1" V10=ALLP "$NOPGEN" $ISO
./d1y.sh D11n_1_recHash_deadsafe    TypeOK,InvDeadClearSafe "" $C "$FN1" V10=ALLP "$NOPGEN"
./d1y.sh D11n_1_pgen_all_advclear   TypeOK,InvNoAdvClear "" $C "$FN1" V10=ALLP V11=ALL $ISO 'Mode={"pgen_all"}'
./d1y.sh D11n_1_pgen_all_devreach   TypeOK,InvDevReach "" $C "$FN1" V10=ALLP V11=ALL $ISO 'Mode={"pgen_all"}'
./d1y.sh D11n_1_noxchk_deadsafe     TypeOK,InvDeadClearSafe "" $C 'FN={10, 129}' V10=ALLP V11=ALL $ISO 'Mode={"pgen_noxchk"}'
# ---- #2 positive: forged number leads the matured head (real epochs 9 d / {7, 9}); bound 24 + T_PEND + 1 = 27
I2=TypeOK,InvDevReach,InvNoFalseDev,InvDevProposable,InvNoAdvClear,InvDeadClearSafe,TrackDev
NEVER='PNeverProp == ~(devT0 >= 0 /\ now >= devT0 + 60 /\ slot.kind = "none")'
./d1y.sh D11_2_pii2_isolated_e9  $I2 "" $C "$FN1" V10=ALLP V11=ALL $ISO 'ELEN={9}' DEVB=27
./d1y.sh D11_2_pii2_isolated_e79 $I2 "" $C "$FN1" V10=ALLP V11=ALL $ISO 'ELEN={7, 9}' DEVB=27
MCEXTRA="$NEVER" ./d1y.sh D11_2_pii2_isolated_e9_never $I2,PNeverProp "" $C "$FN1" V10=ALLP V11=ALL $ISO 'ELEN={9}' DEVB=27 TMAX=105
# "<" instead of "<=" (the fallback the draft fixes when header time is not strictly increasing)
./d1y.sh D11_2_pii2_lt_isolated_e9  $I2 "" $C "$FN1" V10=ALLP V11=ALL $ISO 'ELEN={9}' DEVB=28 'CMP="lt"'
MCEXTRA='PNpd3 == npd <= TP + 2' ./d1y.sh D11o_2_pii2_lt_npd TypeOK,PNpd3,TrackDev "" $C "$FN1" V10=ALLP V11=ALL $ISO 'ELEN={9}' DEVB=28 'CMP="lt"'
# non-strict header time (main session: header_ts >= parent_ts), both comparisons
./d1y.sh D11_2_pii2_ns_le_isolated_e9 TypeOK,InvDevReach,InvDevProposable,TrackDev "" $C "$FN1" V10=ALLP V11=ALL $ISO 'ELEN={9}' DEVB=28 'TS="nonstrict"'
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
echo "$(date +%H:%M:%S) NOTE lists/01_c1_pii.sh finished" >> results.log
