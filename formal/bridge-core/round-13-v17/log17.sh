#!/bin/bash
# usage: log17.sh <Module> <name> <params text>   one line per run into results.log (same format as rounds 8 - 10)
HERE="$(cd "$(dirname "$0")" && pwd)"; mod="$1"; name="$2"; par="$3"
cd "$HERE/runs/$name" || exit 2
res="$(grep -E 'Invariant .* is violated|Temporal properties were violated|Action property .* is violated|No error has been found|Error: ' tlc.log | head -1)"
[ -z "$res" ] && res="NOT FINISHED (timeout): bounded result only"
st="$(grep -E 'states generated, .* distinct' tlc.log | tail -1)"
[ -z "$st" ] && st="$(grep -E 'Progress\(' tlc.log | tail -1 | sed -E 's/.*Progress\(([0-9]+)\).*: ([0-9,]+) states generated.*, ([0-9,]+) distinct states found.*, ([0-9,]+) states left on queue.*/\2 states generated, \3 distinct states found, \4 states left on queue (last progress line)/')"
mx="$(grep -oE '"NEW[A-Z0-9]+", [0-9]+' tlc.log | sort -t, -k1,1 -k2,2n | awk -F', ' '{m[$1]=$2} END{for(k in m) printf "%s=%s ", k, m[k]}')"
dp="$(grep -oE 'search is [0-9]+' tlc.log | grep -oE '[0-9]+')"; [ -z "$dp" ] && dp="$(grep -cE '^State [0-9]+:' tlc.log)(trace)"
[ "$dp" = "0(trace)" ] && dp="$(grep -E 'Progress\(' tlc.log | tail -1 | grep -oE 'Progress\([0-9]+' | grep -oE '[0-9]+')(progress)"
echo "$(date +%H:%M:%S) GEN $mod $name | $res | $mx| $st | depth $dp | $(grep -E '^exit=' tlc.log) | $par" >> "$HERE/results.log"
tail -1 "$HERE/results.log" | cut -c1-330
