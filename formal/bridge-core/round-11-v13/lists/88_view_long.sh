#!/bin/bash
# C.1 #1 (a)(b)(c)(e) under the VIEW reduction (validated in lists 11 / 11b): the same configurations as 70_c1_1_long.sh,
# states that differ only in hidden ghosts identified.  Properties read VIEW variables only (TrackDevV instead of TrackDev,
# no TypeOK).  usage: 88_view_long.sh <item>
cd 〈模型目录〉/v13; export TMO=3600
VW='VW == <<niu, exitv, vetov, act0, be, slot, rslot, wendAt, devT0, repl, mt, advClr, ripe, hT, execDead, resur, hts, hd, rb, cosDl, cosBad, osig, osdl, pcut, kcut, ps, px, pxd>>
VWL == <<VW, lcs>>
TrackDevV == IF devT0 >= 0 /\ now - devT0 > TLCGet(6) THEN TLCSet(6, now - devT0) /\ PrintT(<<"NEWDEV", now - devT0>>) ELSE TRUE
PEp2 == (devT0 >= 0 /\ act0.f = 1 /\ now >= devT0 + TP + 1) => (slot.kind = "dev" \/ DevAny)
PEpL == (devT0 >= 0 /\ act0.f = 1 /\ now >= devT0 + TP + 1 + LagX) => (slot.kind = "dev" \/ DevAny)
Mono == w'"'"' >= w'
C="SunH=14 SunE=14 TMAX=84 Cap129=TRUE"; FN1='FN={129}'; FB='FN={10, 129}'; ISO="D2Closed=FALSE"
IV=InvDevReach,InvNoFalseDev,InvNoAdvClear,InvDeadClearSafe,InvNoResurrect,PEp2,TrackDevV
V='VIEW VW'; VM='VIEW VW
ACTION_CONSTRAINT Mono'
case "$1" in
 a79t63)  MCEXTRA="$VW" CFGEXTRA="$V" TEXT=1 ./d1w.sh V13_1b_ns_lt_e79_t63  $IV "" $C "$FN1" V10=ALLP $ISO 'ELEN={7, 9}' DEVB=29 TMAX=63 ;;
 a79)     MCEXTRA="$VW" CFGEXTRA="$V" TEXT=1 ./d1w.sh V13_1b_ns_lt_e79      $IV "" $C "$FN1" V10=ALLP $ISO 'ELEN={7, 9}' DEVB=29 ;;
 a789t63) MCEXTRA="$VW" CFGEXTRA="$V" TEXT=1 ./d1w.sh V13_1b_ns_lt_e789_t63 $IV "" $C "$FN1" V10=ALLP $ISO 'ELEN={7, 8, 9}' DEVB=29 TMAX=63 ;;
 a789)    MCEXTRA="$VW" CFGEXTRA="$V" TEXT=1 ./d1w.sh V13_1b_ns_lt_e789     $IV "" $C "$FN1" V10=ALLP $ISO 'ELEN={7, 8, 9}' DEVB=29 TMAX=70 ;;
 b56)     MCEXTRA="$VW" CFGEXTRA="$VM" TEXT=1 ./d1w.sh V13_1b_e789_mono_t56 $IV "" $C "$FN1" V10=ALLP $ISO 'ELEN={7, 8, 9}' DEVB=29 TMAX=56 ;;
 b70)     MCEXTRA="$VW" CFGEXTRA="$VM" TEXT=1 ./d1w.sh V13_1b_e789_mono     $IV "" $C "$FN1" V10=ALLP $ISO 'ELEN={7, 8, 9}' DEVB=29 TMAX=70 ;;
 c1)      MCEXTRA="$VW" CFGEXTRA="$V" TEXT=1 ./d1w.sh V13_1c_d1cap_lag1_e9 InvDevReach,InvNoFalseDev,InvNoAdvClear,InvDeadClearSafe,PEpL,TrackDevV "" $C "$FN1" V10=ALLP $ISO 'ELEN={9}' LagX=1 DEVB=30 TMAX=70 ;;
 c3)      TMO=900; MCEXTRA="$VW" CFGEXTRA="$V" TEXT=1 ./d1w.sh V13_1c_d1cap_lag3_e9 InvDevReach,InvNoFalseDev,InvNoAdvClear,InvDeadClearSafe,PEpL,TrackDevV "" $C "$FN1" V10=ALLP $ISO 'ELEN={9}' LagX=3 DEVB=32 TMAX=70 ;;
 e3b)     TMO=900; MCEXTRA="$VW
TrackDevTotV == IF DevTot > TLCGet(13) THEN TLCSet(13, DevTot) /\ PrintT(<<"NEWDEVTOT", DevTot>>) ELSE TRUE" CFGEXTRA='VIEW VWL' TEXT=1 ./d1w.sh V13_3b_spring_capto28_e79 $IV,InvDevTotal,TrackDevTotV "" $C "$FB" V10=ALLP $ISO DEVB=29 CapTo=28 TMAX=84 'ELEN={7, 9}' ;;
 e9)      TMO=900; MCADD="$VW" CFGEXTRA="$V" ./rg13.sh D12_9_stop_fn_t63 V13_9_stop_fn_t63 CoreV13D1Auth CoreV12D1Auth V13=ALL INV=InvDevReach,InvNoAdvClear,InvDeadClearSafe,InvNoFalseDev,TrackDevV ;;
esac
