#!/bin/bash
# D2-16 / I-80 again: the header-time runs of list 60 without 'ELEN = {7, 9}' are VACUOUS - with real epochs of exactly
# CRV_EPOCH_MIN = 7 d the boundary block cannot lag at all (snapshot >= previous snapshot + 7 d and <= real time), so its
# header time can never be below that of an earlier block.  Redone with real epoch lengths {7, 9} and {9}.
cd 〈模型目录〉/v13; export TMO=1200 NOSKIP=1   # (the names put on .skip for list 60 are run here)
D2='Role="D2" NVals={24} FN={24} SunH=999 SunE=999 V10=ALLP OthCap=TRUE LagX=2 TsBack=1'
NTS='V13={"nodisp", "fbfinal", "c14", "a51"}'; E='ELEN={7, 9}'; E9='ELEN={9}'
I3=TypeOK,InvNoFalseDev,InvNoFalseProp,InvNoFalseExec
# negative: without the guest constraint the false P-ii is proposed and executes
TEXT=1 ./d1w.sh D13n_6_ts_off_dev TypeOK,InvNoFalseDev "" $D2 "$NTS" TMAX=49 "$E"
TEXT=1 ./d1w.sh D13n_6_ts_off_exec TypeOK,InvNoFalseExec "" $D2 "$NTS" TMAX=49 "$E"
# positive: with D2-16 the false P-ii never executes ...
TEXT=1 ./d1w.sh D13_6_ts_on_exec_e9_t63 TypeOK,InvNoFalseExec "" $D2 TMAX=63 "$E9"
TEXT=1 ./d1w.sh D13_6_ts_on_exec_e79_t56 TypeOK,InvNoFalseExec "" $D2 TMAX=56 "$E"
# ... but it is still proposed (N11-2)
TEXT=1 ./d1w.sh D13x_6_ts_on_dev TypeOK,InvNoFalseDev "" $D2 TMAX=49 "$E"
TEXT=1 ./d1w.sh D13x_6_ts_on_prop TypeOK,InvNoFalseProp "" $D2 TMAX=49 "$E"
# candidate rotmono (not the text)
TEXT=1 ./d1w.sh D13c_6_ts_on_rotmono_e9_t63 $I3 "" $D2 TMAX=63 "$E9" 'C13={"rotmono"}'
TEXT=1 ./d1w.sh D13c_6_ts_on_rotmono_e79_t56 $I3 "" $D2 TMAX=56 "$E" 'C13={"rotmono"}'
# candidate rotmono WITHOUT the guest constraint: the honest chain does not rotate past the regression, the registry goes on
TEXT=1 ./d1w.sh D13c_6_rotmono_tsoff $I3 "" $D2 "$NTS" TMAX=49 "$E" 'C13={"rotmono"}'
# target = the honest D1 chain (Working 129 after the window: pure-signature rotation), captured D2 co-signs
D1T='SunH=7 SunE=7 V10=ALLP OthCap=TRUE D2Cap=TRUE LagX=2 TsBack=1'
TEXT=1 ./d1w.sh D13x_6_d1tgt_ts_on_dev TypeOK,InvNoFalseDev "" $D1T TMAX=42 "$E9"
TEXT=1 ./d1w.sh D13_6_d1tgt_ts_on_exec TypeOK,InvNoFalseExec "" $D1T TMAX=42 "$E9"
TEXT=1 ./d1w.sh D13c_6_d1tgt_rotmono $I3 "" $D1T TMAX=42 "$E9" 'C13={"rotmono"}'
