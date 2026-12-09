#!/bin/bash
# D2-16 positive and candidate rotmono at a horizon that can be exhausted (届长 9 d, 45 days: five boundaries)
cd 〈模型目录〉/v13; export TMO=900
D2='Role="D2" NVals={24} FN={24} SunH=999 SunE=999 V10=ALLP OthCap=TRUE LagX=2 TsBack=1'; E9='ELEN={9}'
TEXT=1 ./d1w.sh D13_6_ts_on_exec_e9_t45 TypeOK,InvNoFalseExec "" $D2 TMAX=45 "$E9"
TEXT=1 ./d1w.sh D13c_6_ts_on_rotmono_e9_t45 TypeOK,InvNoFalseDev,InvNoFalseProp,InvNoFalseExec "" $D2 TMAX=45 "$E9" 'C13={"rotmono"}'
TEXT=1 ./d1w.sh D13x_6_ts_on_dev_e9_t45 TypeOK,InvNoFalseDev "" $D2 TMAX=45 "$E9"
