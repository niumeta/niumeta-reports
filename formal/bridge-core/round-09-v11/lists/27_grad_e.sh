#!/bin/bash
# W108r: C.2 #11 with a forged graduation bit, exhaustive on 8 windows (9 windows: lists/25, 1200 s)
cd "$(dirname "$0")/.."; export TMO=1200
./gr11.sh Gr11c_forged_t8 TypeOK,InvForgedFlipCleanG11,InvForgedSegCovered "" CrossMode=\"v11\" TrackBad=TRUE ForgePV=TRUE TMAX=8 SUNE=7 BACK=6 "NSet={9, 262}"
echo "$(date +%H:%M:%S) NOTE lists/27_grad_e.sh finished" >> results.log
