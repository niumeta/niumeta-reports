#!/bin/bash
# usage: gen.sh <Module> <name> <INVARIANTS comma> <PROPERTIES comma> "K = v" "K = v" ...
# generic runner for the small v4 side modules (CoreV4VetoCap, CoreV4Latch, CoreV4LQ, CoreV4FQ, CoreV4Wd):
# writes runs/<name>/MC.cfg, runs TLC (<= 2g heap), appends one line to results.log
HERE="$(cd "$(dirname "$0")" && pwd)"; mod="$1"; name="$2"; invs="$3"; props="$4"; shift 4
d="$HERE/runs/$name"; mkdir -p "$d"; ln -sf "$HERE/$mod.tla" "$d/$mod.tla"
{ echo "SPECIFICATION ${SPECNAME:-Spec}"; echo "CONSTANTS"; for kv in "$@"; do echo "  $kv"; done
  for i in ${invs//,/ }; do echo "INVARIANT $i"; done; for i in ${props//,/ }; do echo "PROPERTY $i"; done; } > "$d/MC.cfg"
echo "$*" > "$d/params.txt"
cap=$(cat "$HERE/WORKERCAP" 2>/dev/null || echo 4); W="${WORKERS:-6}"; [ "$W" -gt "$cap" ] && W=$cap
cd "$d"; rm -rf states jtmp; mkdir -p jtmp; start=$(date +%s)
nice -n 10 taskset -c "${CPUSET:-8-15}" timeout "${TMO:-7200}" java -Xmx"${XMX:-1500m}" -XX:MaxDirectMemorySize=${DIRECT:-1g} -Djava.io.tmpdir="$PWD/jtmp" -XX:+UseParallelGC -XX:ParallelGCThreads=2 -Dtlc2.tool.fp.FPSet.impl=tlc2.tool.fp.OffHeapDiskFPSet \
  -cp "$HERE/../tools/tla2tools.jar" tlc2.TLC -workers "$W" -deadlock -fpmem ${FPM:-0.008} -metadir states -config MC.cfg "$mod.tla" > tlc.log 2>&1
rc=$?; end=$(date +%s); echo "exit=$rc wall=$((end-start))s" >> tlc.log; rm -rf states jtmp
res="$(grep -E 'Invariant .* is violated|Temporal properties were violated|Action property .* is violated|No error has been found|Error: ' tlc.log | head -1)"
st="$(grep -E 'states generated, .* distinct' tlc.log | tail -1)"
mx="$(grep -oE '"NEW[A-Z]+", [0-9]+' tlc.log | sort -t, -k1,1 -k2,2n | awk -F', ' '{m[$1]=$2} END{for(k in m) printf "%s=%s ", k, m[k]}')"
echo "$(date +%H:%M:%S) GEN $mod $name | $res | $mx| $st | depth $(grep -oE 'search is [0-9]+' tlc.log | grep -oE '[0-9]+') | exit=$rc wall=$((end-start))s | $*" >> "$HERE/results.log"
tail -1 "$HERE/results.log" | cut -c1-400
