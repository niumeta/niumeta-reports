#!/bin/bash
cd "$(dirname "$0")/.."; export TMO=300
INV=TypeOK,InvNoNewLever,InvBrake,InvRelease,InvOnce
./wd8.sh SMOKE8_W_v7 129 44 65 44 44 24 1 1 V7 since $INV v7
./wd8.sh SMOKE8_W_v7_fine 129 44 65 44 44 24 1 1 V7 since $INV v7 Fine=TRUE CountRst=TRUE
./wd8.sh SMOKE8_W_v8 129 44 65 44 44 24 1 1 V7 since $INV,InvBelow,InvNoAdvEnd,InvNoAdvEndAny v8
./wd8.sh SMOKE8_W_v8_fine 129 44 65 44 44 24 1 1 V7 since $INV,InvBelow,InvNoAdvEnd,InvNoAdvEndAny v8 Fine=TRUE
./wd8.sh SMOKE8_W_mix_v7 129 44 65 1 43 24 1 1 V7 since TypeOK,InvNoAdvEnd v7
./wd8.sh SMOKE8_W_mix_v8 129 44 65 1 43 24 1 1 V7 since $INV,InvBelow,InvNoAdvEnd,InvNoAdvEndAny v8
