#!/bin/bash
HERE="$(cd "$(dirname "$0")" && pwd)"
while IFS=';' read -r name params; do
  name="$(echo $name)"; [ -z "$name" ] && continue
  "$HERE/mkv.py" "$name" $params >/dev/null
  "$HERE/run.sh" "$name" 12 8g >/dev/null
  log="$HERE/runs/$name/tlc.log"
  res="$(grep -E 'Invariant .* is violated|No error has been found|Error: ' "$log" | head -1)"
  st="$(grep -E 'states generated, .* distinct' "$log" | tail -1)"
  echo "$(date +%H:%M:%S) VETO $name | $res | $st | depth $(grep -oE 'search is [0-9]+' "$log" | grep -oE '[0-9]+') | $(grep -E '^exit=' "$log") | $params" >> "$HERE/results.log"
done < "$1"
