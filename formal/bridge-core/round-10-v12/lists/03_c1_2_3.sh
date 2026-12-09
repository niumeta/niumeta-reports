#!/bin/bash
# C.1 #2 (I-74 per deviation episode) and #3 (provGen role condition; small-epoch springboard landing back on a committed record)
cd "$(dirname "$0")/.."; export TMO=1800
C="SunH=14 SunE=14 TMAX=84 Cap129=TRUE"; FN1='FN={129}'; ISO="D2Closed=FALSE"; M=CoreV12D1Auth; O=CoreV11D1Auth
PE='PEp1 == (devT0 >= 0 /\ act0.f = 1 /\ now >= devT0 + TP) => (slot.kind = "dev" \/ DevAny)
PEp2 == (devT0 >= 0 /\ act0.f = 1 /\ now >= devT0 + TP + 1) => (slot.kind = "dev" \/ DevAny)
PNpd3 == npd <= TP + 1
PReDev == ~(slot.kind = "dev" /\ slot.pgc /\ act0.f = 1)
PNoLand == [][~(act0.f = 1 /\ act0.n < 129 /\ act0.f'"'"' = 0)]_vars'
PE=${PE//act0.f\'/act0\'.f}
# ---- #2: PEp2 / PEp3 as main properties (V12 = ALL); one day tighter and the consecutive count fail under "<"
./rg12.sh D11_2b_ep_strict_lt D12_2_ep_strict_lt $M $O V12=ALL
./rg12.sh D11_2b_ep_ns_lt     D12_2_ep_ns_lt     $M $O V12=ALL
./rg12.sh D11o_2b_ep_ns_lt_p2 D12_2_ep_ns_lt_p2  $M $O V12=ALL
./rg12.sh D11n_2b_ep_strict_lt_tight D12n_2_ep_strict_lt_tight $M $O V12=ALL
MCADD="$PE" ./rg12.sh D11o_2b_ep_ns_lt_p2 D12n_2_ep_ns_lt_tight $M $O V12=ALL INV=TypeOK,PEp1
MCADD="$PE" ./rg12.sh D11o_2b_ep_ns_lt_p2 D12o_2_npd_ns_lt $M $O V12=ALL INV=TypeOK,PNpd3
# ---- #3 (a): the D2 chain (n = 24) is the deviating chain; honest same-shard D1 co-signs; pure-signature rotation every 7 d
D2C='Role="D2" NVals={24} FN={24} SunH=999 SunE=999 V10=ALLP SmallCap=TRUE'
I3=TypeOK,InvDevReach,InvNoAdvClear,InvDeadClearSafe,InvNoFalseDev,InvNoFalseProp,PEp2,TrackDev
MCEXTRA="$PE" TEXT=1 ./d1z.sh D12n_3a_d2_nopgenrole_advclear TypeOK,InvNoAdvClear "" $D2C DEVB=29 'V12={"hold12"}'
MCEXTRA="$PE" TEXT=1 ./d1z.sh D12n_3a_d2_nopgenrole_devreach TypeOK,InvDevReach "" $D2C DEVB=29 'V12={"hold12"}'
MCEXTRA="$PE" TEXT=1 ./d1z.sh D12_3a_d2_e7  $I3 "" $D2C DEVB=29
MCEXTRA="$PE" TEXT=1 ./d1z.sh D12_3a_d2_e9  $I3 "" $D2C DEVB=29 'ELEN={9}'
MCEXTRA="$PE" TEXT=1 ./d1z.sh D12_3a_d2_e79 $I3 "" $D2C DEVB=29 'ELEN={7, 9}'
MCEXTRA="$PE" TEXT=1 ./d1z.sh D12_3a_d2_e789 TypeOK,InvDevReach,InvNoAdvClear,InvDeadClearSafe,InvNoFalseDev,TrackDev "" $D2C DEVB=29 'ELEN={7, 8, 9}' TMAX=70
./rg12.sh D11n_1_pgen_all_advclear D12n_3_pgen_all_advclear $M $O V12=ALL
./rg12.sh D11n_1_pgen_all_devreach D12n_3_pgen_all_devreach $M $O V12=ALL
# ---- #3 (b): D1, captured 129 epoch -> forged small record -> the small record rotates WITH PROOF onto a committed record
FB='FN={10, 129}'
MCEXTRA="$PE" TEXT=1 ./d1z.sh D12p_3b_land_reachable TypeOK PNoLand $C "$FB" V10=ALLP $ISO
MCEXTRA="$PE" TEXT=1 ./d1z.sh D12p_3b_redev_reachable TypeOK,PReDev "" $C "$FB" V10=ALLP $ISO
I3b=TypeOK,InvDevReach,InvNoAdvClear,InvDeadClearSafe,InvNoResurrect,InvNoFalseDev,InvDevTotal,PEp2,TrackDev,TrackDevTot
MCEXTRA="$PE" TEXT=1 ./d1z.sh D12_3b_spring_cap_iso $I3b "" $C "$FB" V10=ALLP $ISO DEVB=29
MCEXTRA="$PE" TEXT=1 ./d1z.sh D12_3b_spring_capto28_iso $I3b "" $C "$FB" V10=ALLP $ISO DEVB=29 CapTo=28 TMAX=98
MCEXTRA="$PE" TEXT=1 ./d1z.sh D12_3b_spring_capto28 $I3b "" $C "$FB" V10=ALLP DEVB=29 CapTo=28 TMAX=98
MCEXTRA="$PE" TEXT=1 ./d1z.sh D12_3b_spring_capto28_e79 $I3b "" $C "$FB" V10=ALLP $ISO DEVB=29 CapTo=28 TMAX=84 'ELEN={7, 9}'
MCEXTRA="$PE
PTot49 == DevTot <= MAXAGE + TP + TLOCK" TEXT=1 ./d1z.sh D12o_3b_capto28_tot49 TypeOK,PTot49 "" $C "$FB" V10=ALLP $ISO CapTo=28 TMAX=98
