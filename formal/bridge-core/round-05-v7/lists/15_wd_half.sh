#!/bin/bash
# L-3: "attacker starts first" with a reason that lasts one step (CondMax 1): trace-free iff 2 x VL + ... < GRACE.
# Baseline reading (a trace is excused only if the honest signers alone would have left one).
cd "$(dirname "$0")/.."; export FORCE=1 TMO=300
./wd.sh W7r_V7_n129_a44_vl11_cm1_base 129 44 65 44 44 24 1 11 V7 voidable TypeOK,InvNoNewLever TRUE FALSE TRUE 1
./wd.sh W7r_V7_n129_a44_vl12_cm1_base 129 44 65 44 44 24 1 12 V7 voidable TypeOK,InvNoNewLever TRUE FALSE TRUE 1
./wd.sh W7r_V7_n129_a44_vl12_cm1_base_noprestart 129 44 65 44 44 24 1 12 V7 voidable TypeOK,InvNoNewLever TRUE FALSE FALSE 1
echo "$(date +%H:%M:%S) NOTE lists/15_wd_half.sh finished" >> results.log
