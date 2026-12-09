#!/bin/bash
# stops (by the PID in runs/<name>/jvm.pid, nothing else) the full-graph D2-16 runs of list 61 that are replaced by the VIEW
# runs of list 63; ends when list 61 has left queue/running
cd 〈模型目录〉/v13
while [ -e queue/running/60b_61_d216_redo.sh ]; do
  for n in D13_6_ts_on_exec_e9_t63 D13_6_ts_on_exec_e79_t56 D13c_6_ts_on_rotmono_e9_t63 D13c_6_ts_on_rotmono_e79_t56; do
    if [ -s runs/$n/jvm.pid ] && [ ! -e runs/$n/.killed ]; then p=$(cat runs/$n/jvm.pid); touch runs/$n/.killed; kill -TERM "$p" 2>/dev/null && echo "$(date +%H:%M:%S) NOTE $n stopped by PID (full graph too large; VIEW run in list 63 instead)" >> results.log; fi
  done; sleep 5
done
