#!/bin/bash
# W108r.  C.1 #7 again with the corrected ghost xblk (module of 17:30:41): the runs of lists/04 that carry
# InvReanchorNotBlockedByK and started before the correction stopped on a dead P-ii counted as "blocked by the order test".
cd "$(dirname "$0")/.."; export TMO=1800
C="SunH=14 SunE=14 TMAX=84 Cap129=TRUE"; ISO="D2Closed=FALSE"
I7=TypeOK,InvDevReach,InvReanchorNotBlockedByK,InvNoRegress,InvNoAdvClear,InvDeadClearSafe,TrackDev
./d1y.sh D11_7b_dev_e7_isolated $I7 "" $C FN={129} V10=ALLP V11=ALL $ISO
./d1y.sh D11_7b_dev_e7          $I7 "" $C FN={129} V10=ALLP V11=ALL
./d1y.sh D11_7b_dev_e7_fn       $I7 "" $C "FN={10, 129}" V10=ALLP V11=ALL
TMO=1200 ./d1y.sh D11_7b_dev_e79 $I7 "" $C FN={129} V10=ALLP V11=ALL "ELEN={7, 9}" DEVB=27
echo "$(date +%H:%M:%S) NOTE lists/17_c1_7_again.sh finished" >> results.log
