#!/bin/bash
# usage: LANE=big|small run6.sh <name> [extra TLC args...]   -- TLC on runs/<name>/MC_<name>
# Round 4 HARD LIMITS (all JVMs together): <= 8 TLC worker threads, <= 2 GC threads, <= 16 GiB.
#   lane big  : 6 (later 4) workers, cores 8-..,  heap 5g + off-heap 5g, 1 GC thread   (one JVM at a time: flock .lock.big)
#   lane small: 2 (later 4) workers, cores ..-15, heap 3g + off-heap 2g, 1 GC thread   (one JVM at a time: flock .lock.small)
#   lane solo : 8 workers, cores 8-15,  heap 5g + off-heap 6g, 2 GC threads  (takes BOTH locks)
set -u
HERE="$(cd "$(dirname "$0")" && pwd)"; name="$1"; shift
lane="${LANE:-small}"
# worker split between the two lanes: file LANES = "<big> <small>" (read at launch; the sum is kept <= 8 by hand:
# lowered for one lane before it is raised for the other)
read WB WS < "$HERE/LANES" 2>/dev/null || { WB=6; WS=2; }
case "$lane" in
  big)   W=$WB; CPUS=8-$((7 + WB));  XMX=5g; FPG=5; GC=1;;
  solo)  W=8; CPUS=8-15;  XMX=5g; FPG=6; GC=2;;
  *)     W=$WS; CPUS=$((16 - WS))-15; XMX=3g; FPG=2; GC=1;;
esac
cd "$HERE/runs/$name" || exit 2
rm -rf states jtmp; mkdir -p jtmp
if [ "$lane" = solo ]; then exec 8>"$HERE/.lock.big"; flock 8; exec 9>"$HERE/.lock.small"; flock 9
elif [ "$lane" = big ]; then exec 9>"$HERE/.lock.big"; flock 9
else exec 9>"$HERE/.lock.small"; flock 9; fi
start=$(date +%s)
fpopt="-fpmem $(python3 -c "print(round(${FPG}*1024*1024*1024/$(awk '/MemTotal/{print $2*1024}' /proc/meminfo),4))")"
nice -n 15 taskset -c "$CPUS" timeout "${TMO:-7200}" java -Xmx"$XMX" -XX:MaxDirectMemorySize=${FPG}g -Djava.io.tmpdir="$PWD/jtmp" -XX:+UseParallelGC -XX:ParallelGCThreads=$GC -XX:CICompilerCount=2 -Dtlc2.tool.fp.FPSet.impl=tlc2.tool.fp.OffHeapDiskFPSet \
  -cp "$HERE/../tools/tla2tools.jar" tlc2.TLC -workers "$W" -deadlock $fpopt -metadir states -config "MC_$name.cfg" "$@" "MC_$name.tla" > tlc.log 2>&1
rc=$?; end=$(date +%s)
echo "exit=$rc wall=$((end-start))s lane=$lane" >> tlc.log
rm -rf states jtmp
