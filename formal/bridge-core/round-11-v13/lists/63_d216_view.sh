#!/bin/bash
# D2-16 positives and the candidate rotmono under a VIEW (the full graphs with LagX = 2 / TsBack = 1 are 1e8+ states at
# horizon 56 - 63).  VWF = VW of list 11 + fx (InvNoFalseProp / InvNoFalseExec read it).
cd 〈模型目录〉/v13; export TMO=1500
D2='Role="D2" NVals={24} FN={24} SunH=999 SunE=999 V10=ALLP OthCap=TRUE LagX=2 TsBack=1'
NTS='V13={"nodisp", "fbfinal", "c14", "a51"}'; E='ELEN={7, 9}'; E9='ELEN={9}'
PP='VWF == <<niu, exitv, vetov, act0, be, slot, rslot, wendAt, devT0, repl, mt, advClr, ripe, hT, execDead, resur, hts, hd, rb, cosDl, cosBad, osig, osdl, pcut, kcut, ps, px, pxd, fx>>'
V='VIEW VWF'; I3=InvNoFalseDev,InvNoFalseProp,InvNoFalseExec
# validation of this VIEW: the two negatives of list 61 are found again
MCEXTRA="$PP" CFGEXTRA="$V" TEXT=1 ./d1w.sh V13n_6_ts_off_exec InvNoFalseExec "" $D2 "$NTS" TMAX=49 "$E"
MCEXTRA="$PP" CFGEXTRA="$V" TEXT=1 ./d1w.sh V13x_6_ts_on_dev InvNoFalseDev "" $D2 TMAX=49 "$E"
# positives
MCEXTRA="$PP" CFGEXTRA="$V" TEXT=1 ./d1w.sh V13_6_ts_on_exec_e9_t63 InvNoFalseExec "" $D2 TMAX=63 "$E9"
MCEXTRA="$PP" CFGEXTRA="$V" TEXT=1 ./d1w.sh V13_6_ts_on_exec_e79_t56 InvNoFalseExec "" $D2 TMAX=56 "$E"
MCEXTRA="$PP" CFGEXTRA="$V" TEXT=1 ./d1w.sh V13c_6_ts_on_rotmono_e9_t63 $I3 "" $D2 TMAX=63 "$E9" 'C13={"rotmono"}'
MCEXTRA="$PP" CFGEXTRA="$V" TEXT=1 ./d1w.sh V13c_6_ts_on_rotmono_e79_t56 $I3 "" $D2 TMAX=56 "$E" 'C13={"rotmono"}'
