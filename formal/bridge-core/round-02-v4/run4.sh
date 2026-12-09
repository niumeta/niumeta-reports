#!/bin/bash
# usage: run4.sh <name> [workers] [Xmx] [extra TLC args...]   -- TLC on runs/<name>/MC_<name>, log -> runs/<name>/tlc.log
# memory: heap = Xmx; optional FPG=<GiB> off-heap fingerprint set.  Round-2 hard limit: ALL JVMs together <= 16 GiB.
set -u
HERE="$(cd "$(dirname "$0")" && pwd)"
name="$1"; workers="${2:-8}"; xmx="${3:-2g}"; shift; shift 2>/dev/null; shift 2>/dev/null
# coordinator CPU cap (18:15): worker threads of ALL new runs together <= 8; WORKERCAP holds the per-run limit
cap=$(cat "$HERE/WORKERCAP" 2>/dev/null || echo 4); [ "$workers" -gt "$cap" ] && workers=$cap
cd "$HERE/runs/$name" || exit 2
rm -rf states jtmp; mkdir -p jtmp
start=$(date +%s)
fp=""; fpopt=""
if [ -n "${FPG:-}" ]; then fp="-XX:MaxDirectMemorySize=${FPG}g"; fpopt="-fpmem $(python3 -c "print(round(${FPG}*1024*1024*1024/$(awk '/MemTotal/{print $2*1024}' /proc/meminfo),4))")"; else fp="-XX:MaxDirectMemorySize=1g"; fpopt="-fpmem 0.008"; fi
nice -n 10 taskset -c "${CPUSET:-8-15}" timeout "${TMO:-7200}" java -Xmx"$xmx" $fp -Djava.io.tmpdir="$PWD/jtmp" -XX:+UseParallelGC -XX:ParallelGCThreads=2 -Dtlc2.tool.fp.FPSet.impl=tlc2.tool.fp.OffHeapDiskFPSet \
  -cp "$HERE/../tools/tla2tools.jar" tlc2.TLC -workers "$workers" -deadlock $fpopt -metadir states -config "MC_$name.cfg" "$@" "MC_$name.tla" > tlc.log 2>&1
rc=$?
end=$(date +%s)
echo "exit=$rc wall=$((end-start))s" >> tlc.log
rm -rf states jtmp
grep -E "states generated|Error:|is violated|No error|exit=|Finished in|depth of the complete" tlc.log | tail -8
