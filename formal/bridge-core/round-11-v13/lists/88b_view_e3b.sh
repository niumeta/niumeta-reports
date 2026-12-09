#!/bin/bash
# R10-6: D12_3b_spring_capto28_e79 under the VIEW VWL (VW + lcs, read by InvDevTotal); the first attempt (list 88, item e3b)
# failed to parse (a quoting error of the list in an added definition); here the module own TrackDevTot is used.
cd 〈模型目录〉/v13; export TMO=900
VW="VW == <<niu, exitv, vetov, act0, be, slot, rslot, wendAt, devT0, repl, mt, advClr, ripe, hT, execDead, resur, hts, hd, rb, cosDl, cosBad, osig, osdl, pcut, kcut, ps, px, pxd>>
VWL == <<VW, lcs>>
TrackDevV == IF devT0 >= 0 /\\ now - devT0 > TLCGet(6) THEN TLCSet(6, now - devT0) /\\ PrintT(<<1, now - devT0>>) ELSE TRUE
PEp2 == (devT0 >= 0 /\\ act0.f = 1 /\\ now >= devT0 + TP + 1) => (slot.kind = \"dev\" \\/ DevAny)"
C="SunH=14 SunE=14 TMAX=84 Cap129=TRUE"; ISO="D2Closed=FALSE"
MCEXTRA="$VW" CFGEXTRA="VIEW VWL" TEXT=1 ./d1w.sh V13_3b_spring_capto28_e79 InvDevReach,InvNoFalseDev,InvNoAdvClear,InvDeadClearSafe,InvNoResurrect,InvDevTotal,PEp2,TrackDevTot "" $C "FN={10, 129}" V10=ALLP $ISO DEVB=29 CapTo=28 TMAX=84 "ELEN={7, 9}"
