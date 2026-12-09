#!/bin/bash
# D2-16 with the honest D1 chain as target (129 epoch after the window, pure-signature rotation; captured D2 co-signs; a
# block whose header time goes back is committed although D1 is honest) under the VIEW VWF: execution check and candidate
# rotmono (the full-graph runs of list 61 were stopped by PID).
cd 〈模型目录〉/v13; export TMO=1200
D1T='SunH=7 SunE=7 V10=ALLP OthCap=TRUE D2Cap=TRUE LagX=2 TsBack=1'; E9='ELEN={9}'
PP='VWF == <<niu, exitv, vetov, act0, be, slot, rslot, wendAt, devT0, repl, mt, advClr, ripe, hT, execDead, resur, hts, hd, rb, cosDl, cosBad, osig, osdl, pcut, kcut, ps, px, pxd, fx>>'
V='VIEW VWF'; I3=InvNoFalseDev,InvNoFalseProp,InvNoFalseExec
MCEXTRA="$PP" CFGEXTRA="$V" TEXT=1 ./d1w.sh V13_6_d1tgt_ts_on_exec InvNoFalseExec "" $D1T TMAX=42 "$E9"
MCEXTRA="$PP" CFGEXTRA="$V" TEXT=1 ./d1w.sh V13c_6_d1tgt_rotmono $I3 "" $D1T TMAX=42 "$E9" 'C13={"rotmono"}'
