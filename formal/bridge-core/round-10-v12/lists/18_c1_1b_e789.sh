#!/bin/bash
# C.1 #1 (b), {7, 8, 9}: D12_1b_e789_mono_t63 did not finish in 1 800 s (9.9e7 states).  One long attempt at horizon 56
# (window ends on day 14; a deviation that starts by day 27 runs its full 29 days inside the horizon), Working monotone.
cd "$(dirname "$0")/.."; export TMO=3600
C="SunH=14 SunE=14 Cap129=TRUE"; FN1='FN={129}'; ISO="D2Closed=FALSE"
PE='PEp2 == (devT0 >= 0 /\ act0.f = 1 /\ now >= devT0 + TP + 1) => (slot.kind = "dev" \/ DevAny)
Mono == w'"'"' >= w'
I2=TypeOK,InvDevReach,InvNoFalseDev,InvNoAdvClear,InvDeadClearSafe,InvNoResurrect,PEp2,TrackDev
MCEXTRA="$PE" CFGEXTRA='ACTION_CONSTRAINT Mono' TEXT=1 ./d1z.sh D12_1b_e789_mono_t56 $I2 "" $C "$FN1" V10=ALLP $ISO 'ELEN={7, 8, 9}' DEVB=29 TMAX=56
