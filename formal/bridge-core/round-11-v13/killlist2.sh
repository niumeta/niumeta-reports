#!/bin/bash
# stops (by the PID in runs/<name>/jvm.pid) the two remaining full-graph D1-target runs of list 61 (1e8+ states; bounded
# anyway); ends when list 61 has left queue/running
cd 〈模型目录〉/v13
while [ -e queue/running/60b_61_d216_redo.sh ]; do
  for n in D13_6_d1tgt_ts_on_exec D13c_6_d1tgt_rotmono; do
    if [ -s runs/$n/jvm.pid ] && [ ! -e runs/$n/.killed ]; then p=$(cat runs/$n/jvm.pid); touch runs/$n/.killed; kill -TERM "$p" 2>/dev/null && echo "$(date +%H:%M:%S) NOTE $n stopped by PID (full graph too large for the remaining budget)" >> results.log; fi
  done; sleep 5
done
