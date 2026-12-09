#!/bin/bash
# usage: run5.sh <name> [workers<=8] [Xmx] [extra TLC args...]   -- TLC on runs/<name>/MC_<name>; one JVM at a time (flock)
# Round 3 hard limits: <= 8 worker threads in total, ParallelGCThreads = 2, heap + off-heap <= 16 GiB, <= 2 h per run.
set -u
HERE="$(cd "$(dirname "$0")" && pwd)"
name="$1"; workers="${2:-8}"; xmx="${3:-5g}"; shift; shift 2>/dev/null; shift 2>/dev/null
[ "$workers" -gt 8 ] && workers=8
cd "$HERE/runs/$name" || exit 2
rm -rf states jtmp; mkdir -p jtmp
exec 9>"$HERE/.lock"; flock 9
start=$(date +%s)
FPG="${FPG:-6}"; fp="-XX:MaxDirectMemorySize=${FPG}g"; fpopt="-fpmem $(python3 -c "print(round(${FPG}*1024*1024*1024/$(awk '/MemTotal/{print $2*1024}' /proc/meminfo),4))")"
nice -n 15 taskset -c "${CPUSET:-8-15}" timeout "${TMO:-7200}" java -Xmx"$xmx" $fp -Djava.io.tmpdir="$PWD/jtmp" -XX:+UseParallelGC -XX:ParallelGCThreads=2 -XX:CICompilerCount=2 -Dtlc2.tool.fp.FPSet.impl=tlc2.tool.fp.OffHeapDiskFPSet \
  -cp "$HERE/../tools/tla2tools.jar" tlc2.TLC -workers "$workers" -deadlock $fpopt -metadir states -config "MC_$name.cfg" "$@" "MC_$name.tla" > tlc.log 2>&1
rc=$?
end=$(date +%s)
echo "exit=$rc wall=$((end-start))s" >> tlc.log
rm -rf states jtmp
flock -u 9
