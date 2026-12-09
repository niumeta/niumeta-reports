#!/bin/bash
# usage: gen12.sh <Module> <name> <INVARIANTS comma> <PROPERTIES comma> "K = v" "K = v" ...
# Round 10 runner.  Module is looked up in v12/, then ../v11 ... ../v4, .. and COPIED into the run directory (a later edit
# of a module never changes a run that was already generated).  Limits: see run12.sh.
HERE="$(cd "$(dirname "$0")" && pwd)"; mod="$1"; name="$2"; invs="$3"; props="$4"; shift 4
# deferred runs: a name listed in .skip is not run now (NOSKIP=1 runs it); one NOTE line per deferral
if [ -z "${NOSKIP:-}" ] && grep -qxF "$name" "$HERE/.skip" 2>/dev/null; then echo "$(date +%H:%M:%S) NOTE deferred $name (.skip)" >> "$HERE/results.log"; exit 0; fi
src="$HERE/$mod.tla"; for d in ../v11 ../v10 ../v9 ../v8 ../v7 ../v6 ../v5 ../v4 ..; do [ -f "$src" ] || src="$HERE/$d/$mod.tla"; done
d="$HERE/runs/$name"; mkdir -p "$d"; rm -f "$d/$mod.tla"; cp "$src" "$d/$mod.tla"
{ echo "---- MODULE MC_$name ----"; echo "EXTENDS $mod, TLC"; echo "ASSUME \\A i \\in 1..16 : TLCSet(i, 0)"; [ -n "${MCEXTRA:-}" ] && echo "$MCEXTRA"; echo "===="; } > "$d/MC_$name.tla"
{ echo "SPECIFICATION ${SPECNAME:-Spec}"; echo "CONSTANTS"; for kv in "$@"; do echo "  $kv"; done
  for i in ${invs//,/ }; do echo "INVARIANT $i"; done; for i in ${props//,/ }; do echo "PROPERTY $i"; done; [ -n "${CFGEXTRA:-}" ] && echo "$CFGEXTRA"; } > "$d/MC_$name.cfg"
echo "$*" > "$d/params.txt"
TMO="${TMO:-420}" "$HERE/run12.sh" "$name" ${EXTRA:-}
"$HERE/log12.sh" "$mod" "$name" "$*"
