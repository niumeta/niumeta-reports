#!/bin/bash
# W108r: after the resume master (lists 02, 03, 04) and lists/07: the reduced quota list, then the C.1 #10 regression
cd "$(dirname "$0")/.."
tail --pid=1229451 -f /dev/null; tail --pid=1373260 -f /dev/null
for l in 09_c2_quota_b 08_c1_reg; do ./runlist.sh lists/$l.sh; done
echo "$(date +%H:%M:%S) NOTE lists/10_tail_master.sh finished" >> results.log
