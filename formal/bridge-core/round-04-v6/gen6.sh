#!/bin/bash
# usage: [LANE=small|big|solo] gen6.sh <Module> <name> <INVARIANTS comma> <PROPERTIES comma> "K = v" "K = v" ...
# Round 4 runner for the side modules.  Module is looked up in v6/, ../v5/, ../v4/, ../ .  Limits: see run6.sh.
HERE="$(cd "$(dirname "$0")" && pwd)"; mod="$1"; name="$2"; invs="$3"; props="$4"; shift 4
# a run that already has a result line is not repeated (FORCE=1 overrides)
if [ -z "${FORCE:-}" ] && grep -q " GEN $mod $name |" "$HERE/results.log" 2>/dev/null; then exit 0; fi
src="$HERE/$mod.tla"; [ -f "$src" ] || src="$HERE/../v5/$mod.tla"; [ -f "$src" ] || src="$HERE/../v4/$mod.tla"; [ -f "$src" ] || src="$HERE/../$mod.tla"
d="$HERE/runs/$name"; mkdir -p "$d"; ln -sf "$src" "$d/$mod.tla"
{ echo "---- MODULE MC_$name ----"; echo "EXTENDS $mod"; echo "ASSUME TLCSet(1, 0) /\\ TLCSet(2, 0) /\\ TLCSet(3, 0) /\\ TLCSet(4, 0)"; [ -n "${MCEXTRA:-}" ] && echo "$MCEXTRA"; echo "===="; } > "$d/MC_$name.tla"
{ echo "SPECIFICATION ${SPECNAME:-Spec}"; echo "CONSTANTS"; for kv in "$@"; do echo "  $kv"; done
  for i in ${invs//,/ }; do echo "INVARIANT $i"; done; for i in ${props//,/ }; do echo "PROPERTY $i"; done; [ -n "${CFGEXTRA:-}" ] && echo "$CFGEXTRA"; } > "$d/MC_$name.cfg"
echo "$*" > "$d/params.txt"
LANE="${LANE:-small}" TMO="${TMO:-7200}" "$HERE/run6.sh" "$name" ${EXTRA:-}
cd "$d"
res="$(grep -E 'Invariant .* is violated|Temporal properties were violated|Action property .* is violated|No error has been found|Error: ' tlc.log | head -1)"
[ -z "$res" ] && res="NOT FINISHED (timeout): bounded result only"
st="$(grep -E 'states generated, .* distinct' tlc.log | tail -1)"
mx="$(grep -oE '"NEW[A-Z0-9]+", [0-9]+' tlc.log | sort -t, -k1,1 -k2,2n | awk -F', ' '{m[$1]=$2} END{for(k in m) printf "%s=%s ", k, m[k]}')"
dp="$(grep -oE 'search is [0-9]+' tlc.log | grep -oE '[0-9]+')"; [ -z "$dp" ] && dp="$(grep -cE '^State [0-9]+:' tlc.log)(trace)"
echo "$(date +%H:%M:%S) GEN $mod $name | $res | $mx| $st | depth $dp | $(grep -E '^exit=' tlc.log) | $*" >> "$HERE/results.log"
tail -1 "$HERE/results.log" | cut -c1-360
