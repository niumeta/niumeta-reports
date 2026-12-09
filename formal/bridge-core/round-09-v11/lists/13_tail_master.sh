#!/bin/bash
# W108r: after the resume master (lists 02, 03, 04): add-ons, the reduced quota list, the C.1 #10 regression
cd "$(dirname "$0")/.."
tail --pid=1229451 -f /dev/null
for l in 12_addons 09_c2_quota_b 08_c1_reg; do ./runlist.sh lists/$l.sh; done
echo "$(date +%H:%M:%S) NOTE lists/13_tail_master.sh finished" >> results.log
