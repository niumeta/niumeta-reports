#!/bin/bash
# C.1 #1 (a), {7, 8, 9}, 70 days, no premise, VIEW: the 63-day run needed 2 223 s for 1.05e8 states at 8 workers; the 70-day
# run is estimated at ~1.8e8 states, just beyond 3 600 s.  ONE run with a relaxed single-run limit of 5 400 s (NOTE).
cd 〈模型目录〉/v13; export TMO=5400 TMOCAP=5400
VW='VW == <<niu, exitv, vetov, act0, be, slot, rslot, wendAt, devT0, repl, mt, advClr, ripe, hT, execDead, resur, hts, hd, rb, cosDl, cosBad, osig, osdl, pcut, kcut, ps, px, pxd>>
TrackDevV == IF devT0 >= 0 /\ now - devT0 > TLCGet(6) THEN TLCSet(6, now - devT0) /\ PrintT(<<"NEWDEV", now - devT0>>) ELSE TRUE
PEp2 == (devT0 >= 0 /\ act0.f = 1 /\ now >= devT0 + TP + 1) => (slot.kind = "dev" \/ DevAny)'
C="SunH=14 SunE=14 TMAX=84 Cap129=TRUE"; FN1='FN={129}'; ISO="D2Closed=FALSE"
IV=InvDevReach,InvNoFalseDev,InvNoAdvClear,InvDeadClearSafe,InvNoResurrect,PEp2,TrackDevV
MCEXTRA="$VW" CFGEXTRA='VIEW VW' TEXT=1 ./d1w.sh V13_1b_ns_lt_e789 $IV "" $C "$FN1" V10=ALLP $ISO 'ELEN={7, 8, 9}' DEVB=29 TMAX=70
