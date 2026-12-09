#!/bin/bash
# usage: v248_run.sh <stream A|B> <lists/NAME.sh> ...   (V248 takeover of round 13) finite serial runner: runs the given lists one after
# the other in this stream (stream A: lock .lock, cores 8-15; stream B: lock .lockB, cores 16-23; 8 workers, 6g heap + 6g off-heap each
# => at most two JVMs on the machine).  NOTE lines and outputs as q.sh (queue/done/<list>.out).  Stops before the next list if queue/STOP exists.
HERE="$(cd "$(dirname "$0")" && pwd)"; cd "$HERE"; st="$1"; shift
if [ "$st" = B ]; then export LOCKF="$HERE/.lockB" CORES8=16-23; else export LOCKF="$HERE/.lock" CORES8=8-15; fi
export NORELAX=1
for f in "$@"; do
  [ -e queue/STOP ] && break
  b="$(basename "$f")"
  echo "$(date +%H:%M:%S) NOTE [V248 stream $st] list $b started" >> results.log
  bash "$f" > "queue/running/${b%.sh}.out" 2>&1
  cp "$f" "queue/done/$b"; mv "queue/running/${b%.sh}.out" "queue/done/${b%.sh}.out"
  echo "$(date +%H:%M:%S) NOTE [V248 stream $st] list $b finished" >> results.log
done
echo "$(date +%H:%M:%S) NOTE [V248 stream $st] done" >> results.log
