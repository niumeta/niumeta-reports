#!/bin/bash
# ONE serial queue for the rest of round 7 (flock order of several waiting runlist.sh is not FIFO)
cd "$(dirname "$0")/.."
for l in 02c_c1_d1 03b_c1_rest 04_c2_grad 05_c2_dual 06_long; do ./lists/$l.sh > lists/$l.out 2>&1; done
echo "$(date +%H:%M:%S) NOTE lists/10_master.sh finished" >> results.log
