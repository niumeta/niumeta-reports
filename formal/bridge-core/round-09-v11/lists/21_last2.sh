#!/bin/bash
# W108r: O9-3 without any veto: real epoch length {7, 9}, D11a_1_stay_e79 measured 25 d (round 8: 23 d); the same
# configuration under the CANDIDATE node rule (Mode d2_final, not the text)
cd "$(dirname "$0")/.."; export TMO=600
./d1y.sh D11c_1_d2final_stay_e79 TypeOK,InvRecoverReach,InvNoForgedBySmall,InvWriteFresh,InvNoRegress,TrackRec "" SunH=14 SunE=14 TMAX=70 SmallCap=TRUE FN={10} V10=ALL V11=ALL T0Stay=TRUE "ELEN={7, 9}" Mode={\"d2_final\"}
echo "$(date +%H:%M:%S) NOTE lists/21_last2.sh finished" >> results.log
