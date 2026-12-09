#!/bin/bash
# master of the C.1 lists (one serial queue; each list keeps its own .out)
cd "$(dirname "$0")/.."
for l in 02_c1_1 03_c1_2_3 04_c1_4 05_c1_5 06_c1_7_8_9 07_c1_10b 08_c4_d1; do
  ./lists/$l.sh > lists/$l.out 2>&1; echo "$(date +%H:%M:%S) NOTE lists/$l.sh finished" >> results.log
done
