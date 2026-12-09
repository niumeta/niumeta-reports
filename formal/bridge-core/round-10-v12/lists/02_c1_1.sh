#!/bin/bash
# C.1 #1: P-ii second branch "<" under non-strict header time (R11-M1 / N9-1; note 23 v12).  #2 (PEp per episode) rides along.
cd "$(dirname "$0")/.."; export TMO=1800
C="SunH=14 SunE=14 TMAX=84 Cap129=TRUE"; FN1='FN={129}'; ISO="D2Closed=FALSE"; M=CoreV12D1Auth; O=CoreV11D1Auth
PE='PEp1 == (devT0 >= 0 /\ act0.f = 1 /\ now >= devT0 + TP) => (slot.kind = "dev" \/ DevAny)
PEp2 == (devT0 >= 0 /\ act0.f = 1 /\ now >= devT0 + TP + 1) => (slot.kind = "dev" \/ DevAny)
PEpL == (devT0 >= 0 /\ act0.f = 1 /\ now >= devT0 + TP + 1 + LagX) => (slot.kind = "dev" \/ DevAny)
PEpLt == (devT0 >= 0 /\ act0.f = 1 /\ now >= devT0 + TP + LagX) => (slot.kind = "dev" \/ DevAny)'
# ---- negative controls first (short): "<=" (v11 text)
for tp in 1 2 3; do ./rg12.sh D11x_2_lead_ns_le_tp$tp D12x_1_lead_ns_le_tp$tp $M $O V12=ALL; done
./rg12.sh D11_2_lead_strict_le_tp2 D12_1_lead_strict_le_tp2 $M $O V12=ALL
./rg12.sh D11n_2_notime_lead D12n_1_notime_lead $M $O V12=ALL 'TS="nonstrict"' 'CMP="lt"'
./rg12.sh D11n_2_rev_lead    D12n_1_rev_lead    $M $O V12=ALL 'TS="nonstrict"' 'CMP="lt"'
# ---- (c) same-timestamp strings made by a captured D1 (LagX), target = the HONEST D2 chain (n = 24); D1 co-signs anything
D2H='Role="D2" NVals={24} FN={24} SunH=999 SunE=999 V10=ALLP OthCap=TRUE'
IC=TypeOK,InvNoFalseDev,InvNoFalseProp,InvNoFalseExec
TEXT=1 ./d1z.sh D12x_1c_d2tgt_le_lag0 TypeOK,InvNoFalseDev "" $D2H TMAX=84 'ELEN={7, 9}' 'CMP="le"'
TEXT=1 ./d1z.sh D12x_1c_d2tgt_le_lag1 TypeOK,InvNoFalseDev "" $D2H TMAX=84 'ELEN={7, 9}' 'CMP="le"' LagX=1
TEXT=1 ./d1z.sh D12x_1c_d2tgt_le_lag3_exec TypeOK,InvNoFalseExec "" $D2H TMAX=84 'ELEN={7, 9}' 'CMP="le"' LagX=3
TEXT=1 ./d1z.sh D12x_1c_d2tgt_le_lag0_exec TypeOK,InvNoFalseExec "" $D2H TMAX=84 'ELEN={7}' 'CMP="le"'
TEXT=1 ./d1z.sh D12_1c_d2tgt_lag0 $IC "" $D2H TMAX=84 'ELEN={7, 9}'
for l in 1 2 3; do TEXT=1 ./d1z.sh D12_1c_d2tgt_lag$l $IC "" $D2H TMAX=84 'ELEN={7, 9}' LagX=$l; done
TEXT=1 ./d1z.sh D12_1c_d2tgt_lag3_e789 $IC "" $D2H TMAX=63 'ELEN={7, 8, 9}' LagX=3
for tp in 1 3; do TEXT=1 ./d1z.sh D12_1c_d2tgt_lag3_tp$tp $IC "" $D2H TMAX=56 'ELEN={7, 9}' LagX=3 TP=$tp; done
# the honest D1 chain as target, the captured D2 co-signs anything (header time honest: one-granule lag only)
TEXT=1 ./d1z.sh D12_1c_d1tgt_d2cap $IC "" SunH=21 SunE=21 TMAX=56 V10=ALLP OthCap=TRUE D2Cap=TRUE 'ELEN={7, 9}'
TEXT=1 ./d1z.sh D12x_1c_d1tgt_d2cap_le TypeOK,InvNoFalseDev "" SunH=21 SunE=21 TMAX=56 V10=ALLP OthCap=TRUE D2Cap=TRUE 'ELEN={7, 9}' 'CMP="le"'
# ---- (a) the four constant-9-day runs of round 9 again, V12 = ALL
for r in D11_2_lead_ns_lt_tp1 D11_2_lead_ns_lt_tp2 D11_2_lead_ns_lt_tp3 D11_2_pii2_ns_lt_isolated_e9; do ./rg12.sh $r D12_1a_${r#D11_2_} $M $O V12=ALL; done
MCADD="$PE" ./rg12.sh D11_2c_ns_lt_cancel_live D12_1a_c_ns_lt_cancel_live $M $O V12=ALL INV=TypeOK,InvDevReach,InvNoFalseDev,InvNoAdvClear,InvDeadClearSafe,InvNoResurrect,PEp2,TrackDev
# ---- a captured D1 that also sets the header time (LagX), deviating itself (observation C.6 #1; bound + LagX)
for l in 1 3; do
  MCEXTRA="$PE" TEXT=1 ./d1z.sh D12_1c_d1cap_lag${l}_e9 TypeOK,InvDevReach,InvNoFalseDev,InvNoAdvClear,InvDeadClearSafe,PEpL,TrackDev "" $C "$FN1" V10=ALLP $ISO 'ELEN={9}' LagX=$l DEVB=$((29 + l)) TMAX=70
done
MCEXTRA="$PE" TEXT=1 ./d1z.sh D12n_1c_d1cap_lag3_e9_tight TypeOK,PEpLt "" $C "$FN1" V10=ALLP $ISO 'ELEN={9}' LagX=3 TMAX=70
# ---- (b) real epoch length {7, 9} / {7, 8, 9}: horizon 63 first, then the round-9 horizons with the long limit
I2=TypeOK,InvDevReach,InvNoFalseDev,InvNoAdvClear,InvDeadClearSafe,InvNoResurrect,PEp2,TrackDev
MCEXTRA="$PE" TEXT=1 ./d1z.sh D12_1b_ns_lt_e79_t63  $I2 "" $C "$FN1" V10=ALLP $ISO 'ELEN={7, 9}' DEVB=29 TMAX=63
MCEXTRA="$PE" TEXT=1 ./d1z.sh D12_1b_ns_lt_e789_t63 $I2 "" $C "$FN1" V10=ALLP $ISO 'ELEN={7, 8, 9}' DEVB=29 TMAX=63
export TMO=3600
MCEXTRA="$PE" TEXT=1 ./d1z.sh D12_1b_ns_lt_e79  $I2 "" $C "$FN1" V10=ALLP $ISO 'ELEN={7, 9}' DEVB=29
MCEXTRA="$PE" TEXT=1 ./d1z.sh D12_1b_ns_lt_e789 $I2 "" $C "$FN1" V10=ALLP $ISO 'ELEN={7, 8, 9}' DEVB=29 TMAX=70
