#!/bin/bash
# usage: gen10.sh <Module> <name> <INVARIANTS comma> <PROPERTIES comma> "K = v" "K = v" ...
# Round 9 runner for the side modules.  Module is looked up in v8/, ../v7, ../v6, ../v5, ../v4, .. and COPIED into the run
# directory (a later edit of a module never changes a queued run that was already generated).  Limits: see run11.sh.
HERE="$(cd "$(dirname "$0")" && pwd)"; mod="$1"; name="$2"; invs="$3"; props="$4"; shift 4
src="$HERE/$mod.tla"; for d in ../v10 ../v9 ../v8 ../v7 ../v6 ../v5 ../v4 ..; do [ -f "$src" ] || src="$HERE/$d/$mod.tla"; done
d="$HERE/runs/$name"; mkdir -p "$d"; rm -f "$d/$mod.tla"; cp "$src" "$d/$mod.tla"
{ echo "---- MODULE MC_$name ----"; echo "EXTENDS $mod, TLC"; echo "ASSUME TLCSet(1, 0) /\\ TLCSet(2, 0) /\\ TLCSet(3, 0) /\\ TLCSet(4, 0) /\\ TLCSet(5, 0) /\\ TLCSet(6, 0) /\\ TLCSet(7, 0) /\\ TLCSet(8, 0) /\\ TLCSet(9, 0) /\\ TLCSet(10, 0)"; [ -n "${MCEXTRA:-}" ] && echo "$MCEXTRA"; echo "===="; } > "$d/MC_$name.tla"
{ echo "SPECIFICATION ${SPECNAME:-Spec}"; echo "CONSTANTS"; for kv in "$@"; do echo "  $kv"; done
  for i in ${invs//,/ }; do echo "INVARIANT $i"; done; for i in ${props//,/ }; do echo "PROPERTY $i"; done; [ -n "${CFGEXTRA:-}" ] && echo "$CFGEXTRA"; } > "$d/MC_$name.cfg"
echo "$*" > "$d/params.txt"
TMO="${TMO:-420}" "$HERE/run11.sh" "$name" ${EXTRA:-}
cd "$d"
res="$(grep -E 'Invariant .* is violated|Temporal properties were violated|Action property .* is violated|No error has been found|Error: ' tlc.log | head -1)"
[ -z "$res" ] && res="NOT FINISHED (timeout): bounded result only"
st="$(grep -E 'states generated, .* distinct' tlc.log | tail -1)"
[ -z "$st" ] && st="$(grep -E 'Progress\(' tlc.log | tail -1 | sed -E 's/.*Progress\(([0-9]+)\).*: ([0-9,]+) states generated.*, ([0-9,]+) distinct states found.*, ([0-9,]+) states left on queue.*/\2 states generated, \3 distinct states found, \4 states left on queue (last progress line)/')"
mx="$(grep -oE '"NEW[A-Z0-9]+", [0-9]+' tlc.log | sort -t, -k1,1 -k2,2n | awk -F', ' '{m[$1]=$2} END{for(k in m) printf "%s=%s ", k, m[k]}')"
dp="$(grep -oE 'search is [0-9]+' tlc.log | grep -oE '[0-9]+')"; [ -z "$dp" ] && dp="$(grep -cE '^State [0-9]+:' tlc.log)(trace)"
[ "$dp" = "0(trace)" ] && dp="$(grep -E 'Progress\(' tlc.log | tail -1 | grep -oE 'Progress\([0-9]+' | grep -oE '[0-9]+')(progress)"
echo "$(date +%H:%M:%S) GEN $mod $name | $res | $mx| $st | depth $dp | $(grep -E '^exit=' tlc.log) | $*" >> "$HERE/results.log"
tail -1 "$HERE/results.log" | cut -c1-330
