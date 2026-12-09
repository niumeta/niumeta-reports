#!/bin/bash
# ONE serial queue for the rest of round 8 (flock order of several waiting runlist.sh is not FIFO)
cd "$(dirname "$0")/.."
for l in 04_a_r10 03_a_rest 05_a_full 06_b; do ./lists/$l.sh > lists/$l.out 2>&1; done
echo "$(date +%H:%M:%S) NOTE lists/10_master.sh finished" >> results.log
