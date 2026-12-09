#!/bin/bash
# usage: gen5.sh <Module> <name> <INVARIANTS comma> <PROPERTIES comma> "K = v" "K = v" ...
# Round 3 runner for the side modules.  Module is looked up in v5/, then ../v4/, then ../ .
# HARD LIMITS (round 3): every TLC run takes the same flock => strictly ONE JVM at a time; the JVM is pinned to
# 8 cores (taskset), workers <= 8 (default 4), ParallelGCThreads = 2, heap + direct memory <= 16 GiB.
HERE="$(cd "$(dirname "$0")" && pwd)"; mod="$1"; name="$2"; invs="$3"; props="$4"; shift 4
src="$HERE/$mod.tla"; [ -f "$src" ] || src="$HERE/../v4/$mod.tla"; [ -f "$src" ] || src="$HERE/../$mod.tla"
d="$HERE/runs/$name"; mkdir -p "$d"; ln -sf "$src" "$d/$mod.tla"
{ echo "SPECIFICATION ${SPECNAME:-Spec}"; echo "CONSTANTS"; for kv in "$@"; do echo "  $kv"; done
  for i in ${invs//,/ }; do echo "INVARIANT $i"; done; for i in ${props//,/ }; do echo "PROPERTY $i"; done; } > "$d/MC.cfg"
echo "$*" > "$d/params.txt"
W="${WORKERS:-4}"; [ "$W" -gt 8 ] && W=8
cd "$d"; rm -rf states jtmp; mkdir -p jtmp
exec 9>"$HERE/.lock"; flock 9
start=$(date +%s)
nice -n 15 taskset -c "${CPUSET:-8-15}" timeout "${TMO:-7200}" java -Xmx"${XMX:-2g}" -XX:MaxDirectMemorySize=${DIRECT:-1g} -Djava.io.tmpdir="$PWD/jtmp" -XX:+UseParallelGC -XX:ParallelGCThreads=2 -XX:CICompilerCount=2 -Dtlc2.tool.fp.FPSet.impl=tlc2.tool.fp.OffHeapDiskFPSet \
  -cp "$HERE/../tools/tla2tools.jar" tlc2.TLC -workers "$W" -deadlock -fpmem ${FPM:-0.008} -metadir states -config MC.cfg "$mod.tla" > tlc.log 2>&1
rc=$?; end=$(date +%s); echo "exit=$rc wall=$((end-start))s" >> tlc.log; rm -rf states jtmp
flock -u 9
res="$(grep -E 'Invariant .* is violated|Temporal properties were violated|Action property .* is violated|No error has been found|Error: ' tlc.log | head -1)"
st="$(grep -E 'states generated, .* distinct' tlc.log | tail -1)"
mx="$(grep -oE '"NEW[A-Z]+", [0-9]+' tlc.log | sort -t, -k1,1 -k2,2n | awk -F', ' '{m[$1]=$2} END{for(k in m) printf "%s=%s ", k, m[k]}')"
dp="$(grep -oE 'search is [0-9]+' tlc.log | grep -oE '[0-9]+')"; [ -z "$dp" ] && dp="$(grep -cE '^State [0-9]+:' tlc.log)(trace)"
echo "$(date +%H:%M:%S) GEN $mod $name | $res | $mx| $st | depth $dp | exit=$rc wall=$((end-start))s | $*" >> "$HERE/results.log"
tail -1 "$HERE/results.log" | cut -c1-330
