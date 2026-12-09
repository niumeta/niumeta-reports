#!/bin/bash
# new19.sh [wait-pid] : (optionally wait up to 175 s for a pid) then print result lines added since the last call + running jobs
cd 〈模型目录〉/v19; [ -n "${1:-}" ] && timeout 175 tail --pid=$1 -f /dev/null
off=$(cat .woff 2>/dev/null || echo 0); tot=$(wc -l < results.log)
date +%T; ./show19.sh $((off+1)) | cut -c1-${W:-150}; echo $tot > .woff
for r in runs/*/jvm.pid; do [ -e "$r" ] || continue; d=$(dirname $r); echo "RUN $(basename $d): $(grep -E 'Progress\(' $d/tlc.log | tail -1 | sed -E 's/.*Progress\(([0-9]+)\) at [0-9-]+ ([0-9:]+): ([0-9,]+) states generated.*, ([0-9,]+) distinct states found.*, ([0-9,]+) states left.*/\2 depth \1 gen \3 dist \4 left \5/')"; done
