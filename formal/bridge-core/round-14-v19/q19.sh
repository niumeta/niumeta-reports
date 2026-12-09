#!/bin/bash
# q19.sh <pid> [r] : wait up to 175 s for pid, print only result lines added since the last call (r: also the running jobs)
cd 〈模型目录〉/v19; timeout 175 tail --pid=$1 -f /dev/null
off=$(cat .woff 2>/dev/null || echo 0); tot=$(wc -l < results.log)
[ "$tot" -gt "$off" ] && ./show19.sh $((off+1)) | cut -c1-130; echo $tot > .woff
[ -n "${2:-}" ] && { date +%T; for r in runs/*/jvm.pid; do [ -e "$r" ] || continue; d=$(dirname $r); echo "RUN $(basename $d): $(grep -E 'Progress\(' $d/tlc.log | tail -1 | sed -E 's/.*Progress\(([0-9]+)\) at [0-9-]+ ([0-9:]+): ([0-9,]+) states generated.*, ([0-9,]+) distinct states found.*, ([0-9,]+) states left.*/\2 d\1 dist \4 left \5/')"; done; }
exit 0
