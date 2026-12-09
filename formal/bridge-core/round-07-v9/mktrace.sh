#!/bin/bash
# usage: mktrace.sh <run> <trace file name (without .txt)> "<one-line description>" [var,var,...]
HERE="$(cd "$(dirname "$0")" && pwd)"; run="$1"; out="$HERE/traces/$2.txt"; desc="$3"; vars="${4:-}"
{ echo "# $2  (run $run; module $(ls "$HERE/runs/$run" | grep -v '^MC_' | grep '\.tla$' | head -1))"
  echo "# $desc"
  echo "# constants: $(cat "$HERE/runs/$run/params.txt")"
  echo "# $(grep -E 'states generated, .* distinct' "$HERE/runs/$run/tlc.log" | tail -1)"
  if [ -n "$vars" ]; then python3 "$HERE/trc.py" "$run" "$vars"; else python3 "$HERE/trc.py" "$run"; fi | sed 's/, f |-> FALSE//g; s/ |-> / /g; s/\[ kind "none"[^]]*\][^]]*\]/NONE/g'
} > "$out"; wc -l "$out" | awk '{print $1 " lines -> '"$2"'.txt"}'
