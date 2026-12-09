#!/bin/bash
# C.2 #17, M / tie epochs of the small-n series: the 1 h-step runs of 03_p1.sh (S8_n*_M, S8_n*_tie_brake) do not finish
# (the unvoidable stops of an M epoch make the state space deep); here with 6 h steps (SPD = 4).
cd "$(dirname "$0")/.."; export TMO=420
for n in 7 9 10 12 13 20 40 128; do ta=$(( n - (n - 1) / 3 )); ts=$(( n / 3 + 1 )); mj=$(( n / 2 + 1 )); aM=$(( n - ts ))
  ./wd8.sh S8q_n${n}_a${aM}_M $n $ts $mj $aM $ts 4 1 1 V7 since TypeOK,InvBrake,InvBelow,InvNoAdvEnd,InvNoAdvEndAny v8 Fine=TRUE CondMax=6
  [ $(( n % 2 )) -eq 0 ] && ./wd8.sh S8q_n${n}_a$(( n / 2 ))_tie_brake $n $ts $mj $(( n / 2 )) $ts 4 1 1 V7 since TypeOK,InvBrake,InvBelow,InvNoAdvEnd,InvNoAdvEndAny v8 Fine=TRUE CondMax=6
done
echo "$(date +%H:%M:%S) NOTE lists/13_smallM.sh finished" >> results.log
