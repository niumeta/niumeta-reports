#!/bin/bash
# re-run of B5_block after "Lucky = 99" was made deterministic (every set blocking; before, each checkpoint's set was a
# free choice and the queue of un-witnessed checkpoints made the state space exponential)
cd "$(dirname "$0")/.."; export LANE=small TMO=300 FORCE=1
until grep -q 'GEN CoreV6BA B22_pv2_nottl_T ' results.log; do sleep 10; done
./ba6.sh B5_block InvBAStall Lucky=99
