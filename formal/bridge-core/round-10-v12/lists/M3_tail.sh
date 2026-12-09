#!/bin/bash
# master of the tail lists (one serial queue; each list keeps its own .out)
cd "$(dirname "$0")/.."
for l in 12_addons 99_final_regress 13b 90a 90c; do
  ./lists/$l.sh > lists/$l.out 2>&1; echo "$(date +%H:%M:%S) NOTE lists/$l.sh finished" >> results.log
done
