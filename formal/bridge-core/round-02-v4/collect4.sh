#!/bin/bash
# copy every counterexample (runs/<name>/tlc.log with a violation) to traces/<name>.tlc.log (<= 3 MB), and a compact
# one-line-per-day version for CoreV4 runs
HERE="$(cd "$(dirname "$0")" && pwd)"
for f in "$HERE"/runs/*/tlc.log; do
  name="$(basename "$(dirname "$f")")"
  case "$name" in T_*) continue;; esac
  if grep -qE "is violated|properties were violated" "$f"; then
    sz=$(stat -c %s "$f")
    if [ "$sz" -le 3000000 ]; then cp "$f" "$HERE/traces/$name.tlc.log"; else grep -vE '^<<"NEW|^Progress' "$f" | head -c 3000000 > "$HERE/traces/$name.tlc.log"; fi
    if ls "$HERE/runs/$name"/MC_*.cfg >/dev/null 2>&1 && [ -e "$HERE/runs/$name/CoreV4.tla" ]; then "$HERE/trace4.py" "$f" > "$HERE/traces/$name.trace.txt"; fi
  fi
done
ls "$HERE/traces" | wc -l; du -sh "$HERE/traces"
