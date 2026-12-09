#!/bin/bash
# C.1 #1 (b) / C.4 again.  The case split of lists/13 does not help: with the first three epoch lengths fixed (7, 7, 7) the
# state space is as large as before (D12_1b_e79_p777: 1.10e8 states in 1 800 s, not finished) - the bulk lies after day 21.
# (1) Working monotone (ACTION_CONSTRAINT Mono, the premise of the round-9 P-iii runs): exhaustive, full horizons;
# (2) one long attempt each without the premise.
cd "$(dirname "$0")/.."; export TMO=1800
C="SunH=14 SunE=14 Cap129=TRUE"; FN1='FN={129}'; ISO="D2Closed=FALSE"
PE='PEp2 == (devT0 >= 0 /\ act0.f = 1 /\ now >= devT0 + TP + 1) => (slot.kind = "dev" \/ DevAny)
Mono == w'"'"' >= w'
I2=TypeOK,InvDevReach,InvNoFalseDev,InvNoAdvClear,InvDeadClearSafe,InvNoResurrect,PEp2,TrackDev
X='ACTION_CONSTRAINT Mono'
MCEXTRA="$PE" CFGEXTRA="$X" TEXT=1 ./d1z.sh D12_1b_e79_mono_t63  $I2 "" $C "$FN1" V10=ALLP $ISO 'ELEN={7, 9}' DEVB=29 TMAX=63
MCEXTRA="$PE" CFGEXTRA="$X" TEXT=1 ./d1z.sh D12_1b_e789_mono_t63 $I2 "" $C "$FN1" V10=ALLP $ISO 'ELEN={7, 8, 9}' DEVB=29 TMAX=63
MCEXTRA="$PE" CFGEXTRA="$X" TEXT=1 ./d1z.sh D12_1b_e79_mono  $I2 "" $C "$FN1" V10=ALLP $ISO 'ELEN={7, 9}' DEVB=29 TMAX=84
MCEXTRA="$PE" CFGEXTRA="$X" TEXT=1 ./d1z.sh D12_1b_e789_mono $I2 "" $C "$FN1" V10=ALLP $ISO 'ELEN={7, 8, 9}' DEVB=29 TMAX=70
MCEXTRA="$PE" CFGEXTRA="$X" TEXT=1 ./d1z.sh D12_1b_e79_mono_noniso $I2 "" $C "$FN1" V10=ALLP 'ELEN={7, 9}' DEVB=29 TMAX=63
export TMO=3600
MCEXTRA="$PE" TEXT=1 ./d1z.sh D12_1b_ns_lt_e79_t63x $I2 "" $C "$FN1" V10=ALLP $ISO 'ELEN={7, 9}' DEVB=29 TMAX=63
