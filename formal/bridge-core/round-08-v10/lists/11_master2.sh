#!/bin/bash
# second serial queue (after lists/10_master.sh): follow-ups and the regression of the unchanged modules
cd "$(dirname "$0")/.."
for l in 07_follow 08_reg_rest; do ./lists/$l.sh > lists/$l.out 2>&1; done
echo "$(date +%H:%M:%S) NOTE lists/11_master2.sh finished" >> results.log
