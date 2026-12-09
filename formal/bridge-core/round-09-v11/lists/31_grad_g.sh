#!/bin/bash
# W108r: C.2 #11 with a forged graduation bit on 6 windows (the counterexamples of the negative controls need 4 - 5)
cd "$(dirname "$0")/.."; export TMO=900
./gr11.sh Gr11c_forged_t6 TypeOK,InvForgedFlipCleanG11,InvForgedSegCovered "" CrossMode=\"v11\" TrackBad=TRUE ForgePV=TRUE TMAX=6 SUNE=5 BACK=5 "NSet={9, 262}"
./gr11.sh Gr11cn_noseen_seg_t6 TypeOK,InvForgedSegCovered "" CrossMode=\"v11_noseen\" TrackBad=TRUE ForgePV=TRUE TMAX=6 SUNE=5 BACK=5 "NSet={9, 262}"
./gr11.sh Gr11cn_no3_seg_t6 TypeOK,InvForgedSegCovered "" CrossMode=\"v11_no3\" TrackBad=TRUE ForgePV=TRUE TMAX=6 SUNE=5 BACK=5 "NSet={9, 262}"
echo "$(date +%H:%M:%S) NOTE lists/31_grad_g.sh finished" >> results.log
