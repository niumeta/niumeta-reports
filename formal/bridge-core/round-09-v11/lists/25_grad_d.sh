#!/bin/bash
# W108r: Gr11b_forged_t9 of lists/11b did not run (NSet={9,262} was brace-expanded by the shell: NSet = 262 only); again
cd "$(dirname "$0")/.."; export TMO=1200
./gr11.sh Gr11c_forged_t9 TypeOK,InvForgedFlipCleanG11,InvForgedSegCovered "" CrossMode=\"v11\" TrackBad=TRUE ForgePV=TRUE TMAX=9 SUNE=8 BACK=7 "NSet={9, 262}"
echo "$(date +%H:%M:%S) NOTE lists/25_grad_d.sh finished" >> results.log
