#!/bin/bash
# usage: run16.sh <name> [extra TLC args...]   -- TLC on runs/<name>/MC_<name>
# Round 12 limits (task V111 TLA-12; same as round 11): source machine only (no bed); exactly ONE JVM at a time (flock .lock), nice 15.
#   normal : 8 TLC workers (cores 8-15), heap 6g + off-heap fingerprint set 6g, 2 GC threads   (= rounds 9 / 10)
#   relaxed: 16 TLC workers (cores 8-23), same memory - ONLY when, at the start of the run, no heavy build holds
#            〈源机器数据盘〉/niumeta-heavy-build.lock.owner (file empty) and the 1-min load average is < 12; every relaxed run
#            writes a NOTE line to results.log.  NORELAX=1 forces 8 workers.
#   Single run <= TMO seconds (default 420, cap 3600).  The JVM pid is written to runs/<name>/jvm.pid (only pids recorded
#   there / in .pids are ever signalled; no pgrep / pkill).  All temporary files stay under runs/<name>/ (on /data).
set -u
HERE="$(cd "$(dirname "$0")" && pwd)"; name="$1"; shift
cd "$HERE/runs/$name" || exit 2
case "$PWD" in "$HERE"/runs/*) for x in states jtmp; do [ -d "$PWD/$x" ] && find "$PWD/$x" -depth -delete; done;; *) exit 3;; esac; mkdir -p jtmp
exec 9>"$HERE/.lock"; flock 9
start=$(date +%s)
fpopt="-fpmem $(python3 -c "print(round(6*1024*1024*1024/$(awk '/MemTotal/{print $2*1024}' /proc/meminfo),4))")"
tmo="${TMO:-420}"; cap="${TMOCAP:-3600}"; [ "$tmo" -gt "$cap" ] && tmo="$cap"
[ "$cap" -gt 3600 ] && echo "$(date +%H:%M:%S) NOTE relaxed limit for run $name: single-run limit $tmo s (above the 3 600 s of the appendix; asked for explicitly by the list)" >> "$HERE/results.log"
W=8; CORES=8-15
if [ "${NORELAX:-0}" != 1 ] && [ ! -s 〈源机器数据盘〉/niumeta-heavy-build.lock.owner ] && awk '{exit !($1 < 12)}' /proc/loadavg; then
  W=16; CORES=8-23
  echo "$(date +%H:%M:%S) NOTE relaxed run $name: 16 workers / 6g heap + 6g off-heap (heavy-build lock owner empty, load $(cut -d' ' -f1 /proc/loadavg))" >> "$HERE/results.log"
fi
nice -n 15 taskset -c $CORES timeout "$tmo" java -Xmx6g -XX:MaxDirectMemorySize=6g -Djava.io.tmpdir="$PWD/jtmp" -XX:+UseParallelGC -XX:ParallelGCThreads=2 -XX:CICompilerCount=2 -Dtlc2.tool.fp.FPSet.impl=tlc2.tool.fp.OffHeapDiskFPSet \
  -cp "$HERE/../tools/tla2tools.jar" tlc2.TLC -workers "$W" -deadlock $fpopt -metadir states -config "MC_$name.cfg" "$@" "MC_$name.tla" > tlc.log 2>&1 &
jp=$!; echo "$jp" > jvm.pid; wait "$jp"; rc=$?; end=$(date +%s); rm -f jvm.pid
echo "exit=$rc wall=$((end-start))s workers=$W" >> tlc.log
case "$PWD" in "$HERE"/runs/*) for x in states jtmp; do [ -d "$PWD/$x" ] && find "$PWD/$x" -depth -delete; done;; *) exit 3;; esac
