#!/bin/bash
# C.1 #6 ((A') approve of an in-window small epoch up to epoch age 51 d), #7 (TLA-8 A #4 again), #9 (TLA-8 A #7 again).
# CoreV11D1Auth, V11 = ALL unless stated.  Serial.
cd "$(dirname "$0")/.."; export TMO=1800
NOAPX='V11={"pgen", "pii2", "xhead", "d2x", "hold"}'
PX='P50 == OvhC <= 50 /\ ovhF = 0
P49 == OvhC <= 49
PA25 == OvhA <= 25
P9 == OvhC <= 9
PF0 == ovhF = 0
ProbeNoApx51 == ~(act0.n < 129 /\ act0.f = 0 /\ HasAuth /\ now - act0.snap = ASM /\ ApxOK(FALSE))'
# ---- #6 negative (short)
MCEXTRA="$PX" ./d1y.sh D11n_6_ovh_bound49 P49 "" SunH=15 SunE=70 V10=ALL V11=ALL SmallCap=TRUE 'FN={10}'
MCEXTRA="$PX" ./d1y.sh D11n_6_varB_ovhF PF0 "" SunH=70 SunE=70 GradMay=TRUE V10=ALL V11=ALL SmallCap=TRUE 'FN={10}' 'Mode={"varB"}'
MCEXTRA="$PX" ./d1y.sh D11n_6_alive_relaxed PA25 "" SunH=15 SunE=70 V10=ALL V11=ALL SmallCap=TRUE 'FN={10}' 'Mode={"apx_alive"}'
MCEXTRA="$PX" ./d1y.sh D11n_6_noapx_outage TypeOK,InvOutageWindow "" SunH=70 SunE=70 TMAX=77 V10=ALL "$NOAPX" RegOut=10
MCEXTRA="$PX" ./d1y.sh D11p_6_apx51_reachable ProbeNoApx51 "" SunH=70 SunE=70 TMAX=77 V10=ALL V11=ALL RegOut=10
# ---- #6 positive
I6=TypeOK,P50,PA25,InvGradHardAuth,InvNoForgedBySmall,TrackOvh,TrackOvhA
MCEXTRA="$PX" ./d1y.sh D11_6_ovh_cap    $I6 "" SunH=15 SunE=70 V10=ALL V11=ALL SmallCap=TRUE 'FN={10}'
MCEXTRA="$PX" ./d1y.sh D11_6_ovh_nocoop $I6 "" SunH=15 SunE=70 V10=ALL V11=ALL
MCEXTRA="$PX" ./d1y.sh D11_6_ovh_coop   TypeOK,P9,PA25,TrackOvh "" SunH=15 SunE=70 Coop=TRUE V10=ALL V11=ALL
MCEXTRA="$PX" ./d1y.sh D11_6_ovh_cap_exit $I6 "" SunH=15 SunE=70 TMAX=70 V10=ALL V11=ALL SmallCap=TRUE 'FN={10}' WithExit=TRUE
MCEXTRA="$PX" ./d1y.sh D11_6_regout_window TypeOK,InvOutageWindow,InvGradHardAuth,InvNoForgedBySmall "" SunH=70 SunE=70 TMAX=77 V10=ALL V11=ALL RegOut=10 SmallCap=TRUE 'FN={10}'
MCEXTRA="$PX" ./d1y.sh D11_6_ovh_grad_cap $I6 "" SunH=70 SunE=70 GradMay=TRUE V10=ALL V11=ALL SmallCap=TRUE 'FN={10}'
# ---- #7 TLA-8 A #4 again (order test + P-ii + captured 129 epoch), V11 = ALL; isolated (D2 window open) and not
C="SunH=14 SunE=14 TMAX=84 Cap129=TRUE"; FN1='FN={129}'; ISO="D2Closed=FALSE"
I7=TypeOK,InvDevReach,InvReanchorNotBlockedByK,InvNoRegress,InvNoAdvClear,InvDeadClearSafe,TrackDev
./d1y.sh D11n_7_v9order_e79_isolated TypeOK,InvReanchorNotBlockedByK "" $C "$FN1" 'V10={"sp", "disp", "xsel", "d2w", "pii"}' V11=ALL $ISO 'ELEN={7, 9}'
./d1y.sh D11n_7_v10text_devreach TypeOK,InvDevReach "" $C "$FN1" V10=ALLP $ISO
./d1y.sh D11_7_cap129_small_stay TypeOK,InvReanchorNotBlockedByK,InvNoRegress,InvWriteFresh,InvRecoverReach,TrackRec "" $C 'FN={10}' V10=ALL V11=ALL T0Stay=TRUE
./d1y.sh D11_7_dev_e7_isolated    $I7 "" $C "$FN1" V10=ALLP V11=ALL $ISO
./d1y.sh D11_7_dev_e7             $I7 "" $C "$FN1" V10=ALLP V11=ALL
./d1y.sh D11_7_dev_e7_fn          $I7 "" $C 'FN={10, 129}' V10=ALLP V11=ALL
./d1y.sh D11_7_dev_e79            $I7 "" $C "$FN1" V10=ALLP V11=ALL 'ELEN={7, 9}' DEVB=27
./d1y.sh D11_7_dev_e789           $I7 "" $C "$FN1" V10=ALLP V11=ALL 'ELEN={7, 8, 9}' DEVB=27 TMAX=70
# ---- #9 TLA-8 A #7 again (dead proposals, three kinds)
G="SunH=14 SunE=14 TMAX=84 WitBreak=TRUE"
I9=TypeOK,InvRecoverReach,InvDeadClearSafe,InvNoResurrect,InvWriteFresh,InvNoRegress
./d1y.sh D11n_9_dead_now      TypeOK,InvNoResurrect "" $G V10=ALL V11=ALL 'Mode={"dead_now"}'
./d1y.sh D11n_9_dead_now_safe TypeOK,InvDeadClearSafe "" $G V10=ALL V11=ALL 'Mode={"dead_now"}'
./d1y.sh D11n_9_nodead_fixedrec TypeOK,InvRecoverReach "" $G 'V10={"sp", "ord", "disp", "d2w", "xnew"}' V11=ALL T0Stay=TRUE
./d1y.sh D11_9_cell_ownrec     $I9 "" $G V10=ALL V11=ALL T0Stay=TRUE
./d1y.sh D11_9_cell_ownrec_cap $I9 "" $G V10=ALL V11=ALL T0Stay=TRUE SmallCap=TRUE 'FN={10}'
# P-ii and P-iii enter the cell one after the other (captured 129 epoch that also lets the chain age; D2 window closed)
./d1y.sh D11_9_pii_then_piii TypeOK,InvDeadClearSafe,InvNoResurrect,InvNoAdvClear,InvDevReach,InvHeldWitness,TrackDev "" SunH=14 SunE=14 TMAX=77 Cap129=TRUE 'FN={10, 129}' V10=ALLP V11=ALL
echo "$(date +%H:%M:%S) NOTE lists/04_c1_rest.sh finished" >> results.log
