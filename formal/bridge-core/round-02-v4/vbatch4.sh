#!/bin/bash
# usage: vbatch4.sh <listfile> [workers] [Xmx]     each line:  name ; mkv4.py params
HERE="$(cd "$(dirname "$0")" && pwd)"; w="${2:-6}"; x="${3:-2g}"
while IFS=';' read -r name params; do
  name="$(echo $name)"; [ -z "$name" ] && continue; case "$name" in \#*) continue;; esac
  "$HERE/mkv4.py" "$name" $params >/dev/null
  "$HERE/run4.sh" "$name" "$w" "$x" >/dev/null
  log="$HERE/runs/$name/tlc.log"
  res="$(grep -E 'Invariant .* is violated|No error has been found|Error: ' "$log" | head -1)"
  st="$(grep -E 'states generated, .* distinct' "$log" | tail -1)"
  echo "$(date +%H:%M:%S) VETO $name | $res | $st | depth $(grep -oE 'search is [0-9]+' "$log" | grep -oE '[0-9]+') | $(grep -E '^exit=' "$log") | $params" >> "$HERE/results.log"
done < "$1"
