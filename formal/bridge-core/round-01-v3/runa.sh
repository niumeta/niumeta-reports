#!/bin/bash
# usage: runa.sh <name> <length> [Xmx] [Init|InitAny]  -- Apalache bounded check of ApaInv on runs/<name>/APA_<name>.tla, log -> apalache_len<length>.log
HERE="$(cd "$(dirname "$0")" && pwd)"; name="$1"; len="$2"; xmx="${3:-16g}"; init="${4:-Init}"
cd "$HERE/runs/$name" || exit 2
start=$(date +%s)
JVM_ARGS="-Xmx$xmx" nice -n 10 timeout 7000 "$HERE/tools/apalache-0.47.2/bin/apalache-mc" check --cinit=CInit --init="$init" --next=Next --inv=ApaInv --length="$len" \
  --out-dir="$HERE/runs/$name/apa-out" "APA_$name.tla" > "apalache_len$len.log" 2>&1
rc=$?; end=$(date +%s)
echo "exit=$rc wall=$((end-start))s length=$len" >> "apalache_len$len.log"
grep -E "State [0-9]+: |The outcome|EXITCODE|Checker reports|exit=" "apalache_len$len.log" | tail -5
