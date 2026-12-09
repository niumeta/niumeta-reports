#!/bin/bash
# usage: run10.sh <name> [extra TLC args...]   -- TLC on runs/<name>/MC_<name>
# Round 9 HARD LIMITS (same as round 8) (all JVMs together): <= 8 TLC worker threads, ParallelGCThreads <= 2, <= 16 GiB, ONE serial queue,
#   exactly one JVM at a time (flock .lock): 8 workers, cores 8-15, heap 6g + off-heap fingerprint set 6g, 2 GC threads, nice 15.
#   Single run <= 1800 s (C.1 items) / 420 s (others); TMO default 420 s.  Never edited while anything runs or waits; list changes go into new files.
set -u
HERE="$(cd "$(dirname "$0")" && pwd)"; name="$1"; shift
cd "$HERE/runs/$name" || exit 2
case "$PWD" in "$HERE"/runs/*) for x in states jtmp; do [ -d "$PWD/$x" ] && find "$PWD/$x" -depth -delete; done;; *) exit 3;; esac; mkdir -p jtmp
exec 9>"$HERE/.lock"; flock 9
start=$(date +%s)
fpopt="-fpmem $(python3 -c "print(round(6*1024*1024*1024/$(awk '/MemTotal/{print $2*1024}' /proc/meminfo),4))")"
tmo="${TMO:-420}"; [ "$tmo" -gt 1800 ] && tmo=1800
nice -n 15 taskset -c 8-15 timeout "$tmo" java -Xmx6g -XX:MaxDirectMemorySize=6g -Djava.io.tmpdir="$PWD/jtmp" -XX:+UseParallelGC -XX:ParallelGCThreads=2 -XX:CICompilerCount=2 -Dtlc2.tool.fp.FPSet.impl=tlc2.tool.fp.OffHeapDiskFPSet \
  -cp "$HERE/../tools/tla2tools.jar" tlc2.TLC -workers "${WORKERS:-8}" -deadlock $fpopt -metadir states -config "MC_$name.cfg" "$@" "MC_$name.tla" > tlc.log 2>&1
rc=$?; end=$(date +%s)
echo "exit=$rc wall=$((end-start))s" >> tlc.log
case "$PWD" in "$HERE"/runs/*) for x in states jtmp; do [ -d "$PWD/$x" ] && find "$PWD/$x" -depth -delete; done;; *) exit 3;; esac
