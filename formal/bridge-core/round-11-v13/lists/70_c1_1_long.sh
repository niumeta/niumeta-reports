#!/bin/bash
# C.1 #1 (a)(b)(c)(e): the bounded items of TLA-10 C.1 #1 (b) and of R10-6, one attempt each, limit 3 600 s (appendix).
# CoreV13D1Auth, v13 text (V13 = ALL), TS nonstrict, CMP lt.  usage: 70_c1_1_long.sh <item>
cd 〈模型目录〉/v13; export TMO=${RAWTMO:-3600}
C="SunH=14 SunE=14 TMAX=84 Cap129=TRUE"; FN1='FN={129}'; FB='FN={10, 129}'; ISO="D2Closed=FALSE"
PE='PEp2 == (devT0 >= 0 /\ act0.f = 1 /\ now >= devT0 + TP + 1) => (slot.kind = "dev" \/ DevAny)
PEpL == (devT0 >= 0 /\ act0.f = 1 /\ now >= devT0 + TP + 1 + LagX) => (slot.kind = "dev" \/ DevAny)
Mono == w'"'"' >= w'
I2=TypeOK,InvDevReach,InvNoFalseDev,InvNoAdvClear,InvDeadClearSafe,InvNoResurrect,PEp2,TrackDev
I3b=TypeOK,InvDevReach,InvNoAdvClear,InvDeadClearSafe,InvNoResurrect,InvNoFalseDev,InvDevTotal,PEp2,TrackDev,TrackDevTot
X='ACTION_CONSTRAINT Mono'
case "$1" in
 a79)   MCEXTRA="$PE" TEXT=1 ./d1w.sh D13_1b_ns_lt_e79  $I2 "" $C "$FN1" V10=ALLP $ISO 'ELEN={7, 9}' DEVB=29 ;;
 a789)  MCEXTRA="$PE" TEXT=1 ./d1w.sh D13_1b_ns_lt_e789 $I2 "" $C "$FN1" V10=ALLP $ISO 'ELEN={7, 8, 9}' DEVB=29 TMAX=70 ;;
 b70)   MCEXTRA="$PE" CFGEXTRA="$X" TEXT=1 ./d1w.sh D13_1b_e789_mono $I2 "" $C "$FN1" V10=ALLP $ISO 'ELEN={7, 8, 9}' DEVB=29 TMAX=70 ;;
 b56)   MCEXTRA="$PE" CFGEXTRA="$X" TEXT=1 ./d1w.sh D13_1b_e789_mono_t56 $I2 "" $C "$FN1" V10=ALLP $ISO 'ELEN={7, 8, 9}' DEVB=29 TMAX=56 ;;
 c3)    MCEXTRA="$PE" TEXT=1 ./d1w.sh D13_1c_d1cap_lag3_e9 TypeOK,InvDevReach,InvNoFalseDev,InvNoAdvClear,InvDeadClearSafe,PEpL,TrackDev "" $C "$FN1" V10=ALLP $ISO 'ELEN={9}' LagX=3 DEVB=32 TMAX=70 ;;
 e3b)   TMO=1800; MCEXTRA="$PE" TEXT=1 ./d1w.sh D13_3b_spring_capto28_e79 $I3b "" $C "$FB" V10=ALLP $ISO DEVB=29 CapTo=28 TMAX=84 'ELEN={7, 9}' ;;
 e9)    TMO=1800; ./rg13.sh D12_9_stop_fn_t63 D13_9_stop_fn_t63 CoreV13D1Auth CoreV12D1Auth V13=ALL ;;
 ecap5) declare -A K=([Slots]=5 [VoSlots]=5 [MaxProofLag]=26 [ReanchorAt]=47 [VIM]=26 [AgedIss]=47 [VCM]=1 [WithStops]=FALSE [WithVetoes]=TRUE
          [RecoverOn]=TRUE [RecLo]=2 [RecHi]=25 [RecNewer]=TRUE [DevOn]=TRUE [DevNewer]=FALSE [RotGuard]=TRUE [ReGuard]=FALSE [Split]=TRUE)
        a=(); for k in "${!K[@]}"; do a+=("$k = ${K[$k]}"); done
        MCEXTRA='TrackCap == IF NValid > TLCGet(6) THEN TLCSet(6, NValid) /\ PrintT(<<"NEWCELLS", NValid>>) ELSE TRUE' ./gen13.sh CoreV12VetoCap C13o_cap5_all InvCap,TrackCap "" "${a[@]}" ;;
 # adjacent configurations that may finish (shorter horizons), limit 1 800 s
 a79t49)  TMO=1800; MCEXTRA="$PE" TEXT=1 ./d1w.sh D13_1b_ns_lt_e79_t49 $I2 "" $C "$FN1" V10=ALLP $ISO 'ELEN={7, 9}' DEVB=29 TMAX=49 ;;
 a789t49) TMO=1800; MCEXTRA="$PE" TEXT=1 ./d1w.sh D13_1b_ns_lt_e789_t49 $I2 "" $C "$FN1" V10=ALLP $ISO 'ELEN={7, 8, 9}' DEVB=29 TMAX=49 ;;
 b49)     TMO=1800; MCEXTRA="$PE" CFGEXTRA="$X" TEXT=1 ./d1w.sh D13_1b_e789_mono_t49 $I2 "" $C "$FN1" V10=ALLP $ISO 'ELEN={7, 8, 9}' DEVB=29 TMAX=49 ;;
 c3t56)   TMO=1800; MCEXTRA="$PE" TEXT=1 ./d1w.sh D13_1c_d1cap_lag3_e9_t56 TypeOK,InvDevReach,InvNoFalseDev,InvNoAdvClear,InvDeadClearSafe,PEpL,TrackDev "" $C "$FN1" V10=ALLP $ISO 'ELEN={9}' LagX=3 DEVB=32 TMAX=56 ;;
esac
