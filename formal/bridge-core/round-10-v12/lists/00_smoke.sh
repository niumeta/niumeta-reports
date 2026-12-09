#!/bin/bash
# smoke of the round-10 constants (short horizons)
cd "$(dirname "$0")/.."; export TMO=150
D2='Role="D2" NVals={24} FN={24} SunH=999 SunE=999 V10=ALLP'
TEXT=1 ./d1z.sh S12_d2_lead_lt_lag3 TypeOK,InvNoFalseDev,InvNoFalseProp,InvNoFalseExec "" $D2 TMAX=56 OthCap=TRUE LagX=3 'ELEN={7, 9}'
TEXT=1 ./d1z.sh S12x_d2_lead_le_lag3 TypeOK,InvNoFalseDev "" $D2 TMAX=56 OthCap=TRUE LagX=3 'ELEN={7, 9}' 'CMP="le"'
TEXT=1 ./d1z.sh S12x_d2_lead_le_lag3_exec TypeOK,InvNoFalseExec "" $D2 TMAX=56 OthCap=TRUE LagX=3 'ELEN={7, 9}' 'CMP="le"'
TEXT=1 ./d1z.sh S12_d2cap_pgenrole TypeOK,InvDevReach,InvNoAdvClear,InvDeadClearSafe,InvNoFalseDev,TrackDev "" $D2 TMAX=56 SmallCap=TRUE DEVB=29
TEXT=1 ./d1z.sh S12n_d2cap_nopgenrole TypeOK,InvNoAdvClear "" $D2 TMAX=56 SmallCap=TRUE DEVB=29 'V12={"hold12"}'
