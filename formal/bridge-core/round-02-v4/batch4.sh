#!/bin/bash
# usage: batch4.sh <listfile> [workers] [Xmx]      each line:  name ; check ; mk4.py params
# appends one summary line per run to results.log
HERE="$(cd "$(dirname "$0")" && pwd)"; w="${2:-8}"; x="${3:-2g}"
while IFS=';' read -r name mode params; do
  name="$(echo $name)"; mode="$(echo $mode)"; [ -z "$name" ] && continue; case "$name" in \#*) continue;; esac
  "$HERE/mk4.py" "$name" $params >/dev/null
  "$HERE/run4.sh" "$name" "$w" "$x" >/dev/null
  log="$HERE/runs/$name/tlc.log"
  res="$(grep -E 'Invariant .* is violated|Temporal properties were violated|No error has been found|Error: ' "$log" | head -1)"
  st="$(grep -E 'states generated, .* distinct' "$log" | tail -1)"
  mx="$(grep -oE 'NEWMAX", [0-9]+' "$log" | grep -oE '[0-9]+$' | sort -n | tail -1)"
  ml="$(grep -oE 'NEWLIVE", [0-9]+' "$log" | grep -oE '[0-9]+$' | sort -n | tail -1)"
  mr="$(grep -oE 'NEWREC", [0-9]+' "$log" | grep -oE '[0-9]+$' | sort -n | tail -1)"
  msh="$(grep -oE 'NEWSHARD", [0-9]+' "$log" | grep -oE '[0-9]+$' | sort -n | tail -1)"
  echo "$(date +%H:%M:%S) CHECK $name | $res | maxstall=${mx:-0} maxlive=${ml:-0} maxrec=${mr:-0} maxshard=${msh:-0} | $st | depth $(grep -oE 'search is [0-9]+' "$log" | grep -oE '[0-9]+') | $(grep -E '^exit=' "$log") | $params" >> "$HERE/results.log"
done < "$1"
