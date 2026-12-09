#!/bin/bash
# usage: run19.sh <name> [extra TLC args...]   -- TLC on runs/<name>/MC_<name>      (round 14, task V259 TLA-14)
# Limits (CORE v19 appendix C, handover TLA-14 line; source machine is shared, OOM history):
#   per JVM: 8 TLC workers, heap -Xmx${HEAPG}g + off-heap fingerprint set ${OFFG}g (default 6 + 6 = 12 GiB per job, i.e. inside the
#   12 GiB cap of the handover; the actual values are written into the trailer line of every tlc.log), 2 GC threads, nice 15;
#   at most TWO JVMs on the machine: stream A (lock .lockA, cores 8-15) and stream B (lock .lockB, cores 16-23) - every run takes the
#   lock of its stream (flock), so a stream never has two JVMs;  no JVM is started while MemAvailable < 25 GiB (waits up to 20 min,
#   then the run is skipped with a NOTE).
#   Single run <= TMO seconds (default 420; cap TMOCAP default 2400 - a list that needs more sets both and a NOTE line is written).
#   The JVM pid is written to runs/<name>/jvm.pid; waiting is by PID only (wait); no pgrep / pkill anywhere.
#   All temporary files stay under runs/<name>/ (on /data).
set -u
HERE="$(cd "$(dirname "$0")" && pwd)"; name="$1"; shift
cd "$HERE/runs/$name" || exit 2
case "$PWD" in "$HERE"/runs/*) for x in states jtmp; do [ -d "$PWD/$x" ] && find "$PWD/$x" -depth -delete; done;; *) exit 3;; esac; mkdir -p jtmp
ST="${STREAM:-A}"; if [ "$ST" = B ]; then LOCKF="$HERE/.lockB"; CORES=16-23; else LOCKF="$HERE/.lockA"; CORES=8-15; fi
exec 9>"$LOCKF"; flock 9
start=$(date +%s)
HEAPG="${HEAPG:-6}"; OFFG="${OFFG:-6}"
[ $((HEAPG+OFFG)) -gt 12 ] && { echo "refusing: heap + off-heap > 12 GiB"; exit 4; }
fpopt="-fpmem $(python3 -c "print(round($OFFG*1024*1024*1024/$(awk '/MemTotal/{print $2*1024}' /proc/meminfo),4))")"
tmo="${TMO:-420}"; cap="${TMOCAP:-2400}"; [ "$tmo" -gt "$cap" ] && tmo="$cap"
[ "$cap" -gt 2400 ] && echo "$(date +%H:%M:%S) NOTE long run $name: single-run limit $tmo s (asked for explicitly by the list; appendix C)" >> "$HERE/results.log"
W=8
mw=0; while [ "$(awk '/MemAvailable/{print int($2/1048576)}' /proc/meminfo)" -lt 25 ]; do
  mw=$((mw+1)); if [ "$mw" -gt 40 ]; then echo "$(date +%H:%M:%S) NOTE run $name SKIPPED: MemAvailable < 25 GiB for 20 min" >> "$HERE/results.log"; echo "SKIPPED (memory guard)" > tlc.log; echo "exit=99 wall=0s workers=0" >> tlc.log; exit 0; fi
  sleep 30; done
ma=$(awk '/MemAvailable/{print int($2/1048576)}' /proc/meminfo)
nice -n 15 taskset -c $CORES timeout "$tmo" java -Xmx${HEAPG}g -XX:MaxDirectMemorySize=${OFFG}g -Djava.io.tmpdir="$PWD/jtmp" -XX:+UseParallelGC -XX:ParallelGCThreads=2 -XX:CICompilerCount=2 -Dtlc2.tool.fp.FPSet.impl=tlc2.tool.fp.OffHeapDiskFPSet \
  -cp "$HERE/../tools/tla2tools.jar" tlc2.TLC -workers "$W" -deadlock $fpopt -metadir states -config "MC_$name.cfg" "$@" "MC_$name.tla" > tlc.log 2>&1 &
jp=$!; echo "$jp" > jvm.pid
# disk guard (state queue / fingerprint spill live under runs/<name>/states): stop THIS JVM (by its pid) if its files exceed DISKG GiB
# (default 150) or /data has less than 150 GiB free
( exec 9>&-; trap 'kill $sp 2>/dev/null; exit 0' TERM         # the guard must not hold the stream lock; its sleep dies with it
  while kill -0 "$jp" 2>/dev/null; do sleep 60 & sp=$!; wait $sp; kill -0 "$jp" 2>/dev/null || break
    u=$(du -s --block-size=1G states 2>/dev/null | cut -f1); f=$(df --output=avail --block-size=1G /data | tail -1 | tr -d ' ')
    if [ "${u:-0}" -gt "${DISKG:-150}" ] || [ "${f:-999}" -lt 150 ]; then echo "$(date +%H:%M:%S) NOTE run $name stopped by the disk guard (states ${u} GiB, /data free ${f} GiB)" >> "$HERE/results.log"; kill "$jp"; break; fi
  done ) &
gp=$!
wait "$jp"; rc=$?; end=$(date +%s); rm -f jvm.pid; kill "$gp" 2>/dev/null; wait "$gp" 2>/dev/null
echo "exit=$rc wall=$((end-start))s workers=$W heap=${HEAPG}g offheap=${OFFG}g stream=$ST cores=$CORES limit=${tmo}s memavail_at_start=${ma}G" >> tlc.log
case "$PWD" in "$HERE"/runs/*) for x in states jtmp; do [ -d "$PWD/$x" ] && find "$PWD/$x" -depth -delete; done;; *) exit 3;; esac
