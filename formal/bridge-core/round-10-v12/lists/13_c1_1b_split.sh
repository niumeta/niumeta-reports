#!/bin/bash
# C.1 #1 (b) / C.4: real epoch length {7, 9} and {7, 8, 9}, horizon 63, EXHAUSTIVE BY CASES: one configuration per prefix of
# the first three real epoch lengths (ESEQ, least significant digit = first epoch), free choice from ELEN afterwards.  The
# union of the cases is the whole state space of D12_1b_ns_lt_e79_t63 / _e789_t63 (which did not finish in 1 800 s).
cd "$(dirname "$0")/.."; export TMO=1800
C="SunH=14 SunE=14 TMAX=63 Cap129=TRUE"; FN1='FN={129}'; ISO="D2Closed=FALSE"
PE='PEp2 == (devT0 >= 0 /\ act0.f = 1 /\ now >= devT0 + TP + 1) => (slot.kind = "dev" \/ DevAny)'
I2=TypeOK,InvDevReach,InvNoFalseDev,InvNoAdvClear,InvDeadClearSafe,InvNoResurrect,PEp2,TrackDev
case "${1:-79}" in
79)  for a in 7 9; do for b in 7 9; do for c in 7 9; do
       MCEXTRA="$PE" TEXT=1 ./d1z.sh D12_1b_e79_p$a$b$c $I2 "" $C "$FN1" V10=ALLP $ISO 'ELEN={7, 9}' DEVB=29 ESEQ=$c$b$a
     done; done; done ;;
789) for a in 7 8 9; do for b in 7 8 9; do for c in 7 8 9; do
       MCEXTRA="$PE" TEXT=1 ./d1z.sh D12_1b_e789_p$a$b$c $I2 "" $C "$FN1" V10=ALLP $ISO 'ELEN={7, 8, 9}' DEVB=29 ESEQ=$c$b$a
     done; done; done ;;
esac
