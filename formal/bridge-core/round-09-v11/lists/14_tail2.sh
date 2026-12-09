#!/bin/bash
# W108r: after lists/13_tail_master.sh: the graduation cross-check with a longer limit
cd "$(dirname "$0")/.."
tail --pid=$(cat .tail.pid) -f /dev/null
./runlist.sh lists/11b_grad.sh
echo "$(date +%H:%M:%S) NOTE lists/14_tail2.sh finished" >> results.log
