#!/bin/bash
# C.2 #22 second pass (CoreV8Wd2): in 03_p1.sh the mixed-quorum runs with A > hs report InvNoNewLever violated because the
# ghost "late" is only set when honest signers are inside the stop at the moment the reason goes.  InvNoNewLever2 uses the
# premise without that restriction (see CoreV8Wd2); the other regression invariants are checked in the same runs.
cd "$(dirname "$0")/.."; export TMO=900
I2=TypeOK,InvNoNewLever2,InvBrake,InvRelease,InvOnce,InvBelow,InvNoAdvEnd
./wd8b.sh M8b_v8_n129_hs43_a44 129 44 65 44 43 24 1 1 V7 since $I2 v8
./wd8b.sh M8b_v8_n129_hs30_a31 129 44 65 31 30 24 1 1 V7 since $I2 v8
./wd8b.sh M8b_v8_n129_hs30_a43 129 44 65 43 30 24 1 1 V7 since $I2 v8
./wd8b.sh M8b_v8_n129_hs43_a64_spd4 129 44 65 64 43 4 1 1 V7 since $I2 v8 CondMax=6
./wd8b.sh M8b_v8_n129_hs43_a44_spd4_fine 129 44 65 44 43 4 1 1 V7 since $I2 v8 CondMax=6 Fine=TRUE
./wd8b.sh M8b_v8_n21_hs7_a10 21 8 11 10 7 24 1 1 V7 since $I2 v8 Fine=TRUE
./wd8b.sh M8b_v8_n59_hs19_a29 59 20 30 29 19 24 1 1 V7 since $I2 v8
./wd8b.sh M8b_v8_n10_hs3_a4 10 4 6 4 3 24 1 1 V7 since $I2 v8 Fine=TRUE
echo "$(date +%H:%M:%S) NOTE lists/12_mix2.sh finished" >> results.log
