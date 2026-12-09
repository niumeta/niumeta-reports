#!/bin/bash
# usage: run.sh <name> [workers] [Xmx] [extra TLC args...]   -- runs TLC on runs/<name>/MC_<name>, log -> runs/<name>/tlc.log
set -u
HERE="$(cd "$(dirname "$0")" && pwd)"
name="$1"; workers="${2:-16}"; xmx="${3:-8g}"; shift; shift 2>/dev/null; shift 2>/dev/null
cd "$HERE/runs/$name" || exit 2
rm -rf states
start=$(date +%s)
# FPG=<GiB of off-heap fingerprint memory> (optional; heap + FPG must stay <= 32 GiB)
fp=""; fpopt=""
if [ -n "${FPG:-}" ]; then fp="-XX:MaxDirectMemorySize=${FPG}g"; fpopt="-fpmem $(python3 -c "print(round(${FPG}*1024*1024*1024/$(awk '/MemTotal/{print $2*1024}' /proc/meminfo),4))")"; fi
nice -n 10 timeout 7200 java -Xmx"$xmx" $fp -XX:+UseParallelGC -Dtlc2.tool.fp.FPSet.impl=tlc2.tool.fp.OffHeapDiskFPSet \
  -cp "$HERE/tools/tla2tools.jar" tlc2.TLC -workers "$workers" -deadlock $fpopt -metadir states -config "MC_$name.cfg" "$@" "MC_$name.tla" > tlc.log 2>&1
rc=$?
end=$(date +%s)
echo "exit=$rc wall=$((end-start))s" >> tlc.log
rm -rf states
grep -E "states generated|Error:|is violated|No error|exit=|Finished in|depth of the complete" tlc.log | tail -8
