#!/bin/bash
# W108r: C.2 #11 with a forged graduation bit, smaller again: 8 windows without chain halts, and 7 windows with halts
cd "$(dirname "$0")/.."; export TMO=1200
F="TypeOK,InvForgedFlipCleanG11,InvForgedSegCovered"
./gr11.sh Gr11c_forged_t8_nohalt $F "" CrossMode=\"v11\" TrackBad=TRUE ForgePV=TRUE TMAX=8 SUNE=7 BACK=6 "NSet={9, 262}" HaltOK=FALSE
./gr11.sh Gr11c_forged_t7 $F "" CrossMode=\"v11\" TrackBad=TRUE ForgePV=TRUE TMAX=7 SUNE=6 BACK=5 "NSet={9, 262}"
echo "$(date +%H:%M:%S) NOTE lists/29_grad_f.sh finished" >> results.log
