#!/bin/bash
# budget: stops (by the PID in runs/<name>/jvm.pid, nothing else) the two long witness-break runs of list 41 after 300 s each
# (they are bounded either way); ends when list 41 has left queue/running
cd 〈模型目录〉/v16
while [ -e queue/running/41_c1_3_witbreak_more.sh ]; do
  for n in V16_3_l4_witbreak_e79 V16o_3_gap_e79_witbreak; do
    if [ -s runs/$n/jvm.pid ] && [ ! -e runs/$n/.killed ]; then
      [ -e runs/$n/.seen ] || date +%s > runs/$n/.seen
      if [ $(( $(date +%s) - $(cat runs/$n/.seen) )) -ge 300 ]; then p=$(cat runs/$n/jvm.pid); touch runs/$n/.killed; kill -TERM "$p" 2>/dev/null && echo "$(date +%H:%M:%S) NOTE $n stopped by PID after 300 s (budget; bounded either way)" >> results.log; fi
    fi
  done; sleep 5
done
