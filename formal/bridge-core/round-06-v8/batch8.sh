#!/bin/bash
# usage: [TMO=s] batch8.sh <listfile>      each line:  name ; check ; mk8.py params
HERE="$(cd "$(dirname "$0")" && pwd)"
while IFS=';' read -r name mode params; do
  name="$(echo $name)"; mode="$(echo $mode)"; [ -z "$name" ] && continue; case "$name" in \#*) continue;; esac
  "$HERE/mk8.py" "$name" $params >/dev/null
  "$HERE/run8.sh" "$name" $EXTRA >/dev/null
  log="$HERE/runs/$name/tlc.log"
  res="$(grep -E 'Invariant .* is violated|Temporal properties were violated|No error has been found|Error: ' "$log" | head -1)"
  [ -z "$res" ] && res="NOT FINISHED (timeout): bounded result only"
  st="$(grep -E 'states generated, .* distinct' "$log" | tail -1)"
  [ -z "$st" ] && st="$(grep -E 'Progress\(' "$log" | tail -1 | sed -E 's/.*Progress\(([0-9]+)\).*: ([0-9,]+) states generated.*, ([0-9,]+) distinct states found.*, ([0-9,]+) states left on queue.*/\2 states generated, \3 distinct states found, \4 states left on queue (last progress line)/')"
  mx="$(grep -oE 'NEWMAX", [0-9]+' "$log" | grep -oE '[0-9]+$' | sort -n | tail -1)"
  ml="$(grep -oE 'NEWLIVE", [0-9]+' "$log" | grep -oE '[0-9]+$' | sort -n | tail -1)"
  mr="$(grep -oE 'NEWREC", [0-9]+' "$log" | grep -oE '[0-9]+$' | sort -n | tail -1)"
  msh="$(grep -oE 'NEWSHARD", [0-9]+' "$log" | grep -oE '[0-9]+$' | sort -n | tail -1)"
  dp="$(grep -oE 'search is [0-9]+' "$log" | grep -oE '[0-9]+')"; [ -z "$dp" ] && dp="$(grep -E 'Progress\(' "$log" | tail -1 | grep -oE 'Progress\([0-9]+' | grep -oE '[0-9]+')(progress)"
  echo "$(date +%H:%M:%S) CHECK $name | $res | maxstall=${mx:-0} maxlive=${ml:-0} maxrec=${mr:-0} maxshard=${msh:-0} | $st | depth $dp | $(grep -E '^exit=' "$log") | $params" >> "$HERE/results.log"; tail -1 "$HERE/results.log" | cut -c1-300
done < "$1"
