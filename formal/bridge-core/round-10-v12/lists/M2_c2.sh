#!/bin/bash
# master of the C.1 #6 / C.2 lists (one serial queue)
cd "$(dirname "$0")/.."
for l in 09_c1_6_bkey 10_c2_11_12_13_16 11_c2_14_review; do
  ./lists/$l.sh > lists/$l.out 2>&1; echo "$(date +%H:%M:%S) NOTE lists/$l.sh finished" >> results.log
done
