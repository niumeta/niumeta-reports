#!/bin/bash
# follow-ups of 03_p1.sh: the "no ban of the rest" control under the v7 rule needs single-seat leaves (Fine), which the
# T8n_v7nb_n129_a65 run of 03_p1.sh did not have (it cannot show the violation; its result is not a control).
cd "$(dirname "$0")/.."; export TMO=600
./wd8.sh T8n_v7nb_n129_a65_fine 129 44 65 65 44 4 1 1 V7 since TypeOK,InvNoTraceless v7nb Fine=TRUE CondMax=6
./wd8.sh T8n_v8nb_n129_a67_spd4 129 44 65 67 44 4 1 1 V7 since TypeOK,InvNoTraceless v8nb CondMax=6
./wd8.sh T8_v8_n129_a67_spd4 129 44 65 67 44 4 1 1 V7 since TypeOK,InvBrake,InvBelow,InvNoAdvEnd,InvNoTraceless v8 CondMax=6
./wd8.sh T8_v8_n129_a87_spd4 129 44 65 87 42 4 1 1 V7 since TypeOK,InvBelow,InvNoAdvEnd,InvNoTraceless v8 CondMax=6
./wd8.sh T8_v8_n129_a88_spd4_tl2 129 44 65 88 41 4 1 1 V7 since TypeOK,InvBelow,InvNoAdvEnd,InvNoTraceless v8 CondMax=6 TLMAX=2
./wd8.sh T8o_v8_n129_a88_spd4_tl1 129 44 65 88 41 4 1 1 V7 since TypeOK,InvNoTraceless v8 CondMax=6 TLMAX=1
echo "$(date +%H:%M:%S) NOTE lists/11_fix2.sh finished" >> results.log
