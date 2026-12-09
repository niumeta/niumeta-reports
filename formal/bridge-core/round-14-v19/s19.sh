#!/bin/bash
# usage: s19.sh <stream A|B> <lists/NAME.sh> ...   finite serial runner of round 14: runs the given lists one after the other in this
# stream (STREAM is exported; run19.sh takes the stream's lock and cores => at most one JVM per stream, two on the machine).
# Stops before the next list if queue/STOP exists.  Output of a list: queue/done/<list>.out
HERE="$(cd "$(dirname "$0")" && pwd)"; cd "$HERE"; export STREAM="$1"; shift
for f in "$@"; do
  [ -e queue/STOP ] && break
  b="$(basename "$f")"
  echo "$(date +%H:%M:%S) NOTE [stream $STREAM] list $b started" >> results.log
  bash "$f" > "queue/running/${b%.sh}.out" 2>&1
  cp "$f" "queue/done/$b"; mv "queue/running/${b%.sh}.out" "queue/done/${b%.sh}.out"
  echo "$(date +%H:%M:%S) NOTE [stream $STREAM] list $b finished" >> results.log
done
