#!/bin/bash
# the ONE serial queue of round 13: runs the list scripts found in queue/ in name order, one after the other (each run takes
# .lock in run17.sh, so there is one JVM at a time).  A list is moved to queue/running/ while it runs and to queue/done/
# afterwards (its output: queue/done/<list>.out).  Stops when queue/STOP exists (after the list in progress).
HERE="$(cd "$(dirname "$0")" && pwd)"; cd "$HERE"
exec 7>"$HERE/.qlock"; flock -n 7 || { echo "queue already running"; exit 1; }
while [ ! -e queue/STOP ]; do
  f="$(ls queue/*.sh 2>/dev/null | head -1)"
  if [ -z "$f" ]; then sleep 15; continue; fi
  b="$(basename "$f")"; mv "$f" "queue/running/$b"
  echo "$(date +%H:%M:%S) NOTE list $b started" >> results.log
  bash "queue/running/$b" > "queue/running/${b%.sh}.out" 2>&1
  mv "queue/running/$b" "queue/done/$b"; mv "queue/running/${b%.sh}.out" "queue/done/${b%.sh}.out"
  echo "$(date +%H:%M:%S) NOTE list $b finished" >> results.log
done
echo "$(date +%H:%M:%S) NOTE queue stopped (queue/STOP)" >> results.log
