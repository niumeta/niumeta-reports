#!/bin/bash
# copy every counterexample of the final sweep (runs/<name>/tlc.log) to traces/<name>.tlc.log + a compact one-line-per-day version
HERE="$(cd "$(dirname "$0")" && pwd)"
for f in "$HERE"/runs/[A-Z][0-9]*/tlc.log; do
  name="$(basename "$(dirname "$f")")"
  if grep -qE "is violated|properties were violated" "$f"; then
    cp "$f" "$HERE/traces/$name.tlc.log"
    case "$name" in V*) ;; *) "$HERE/trace.py" "$f" > "$HERE/traces/$name.trace.txt";; esac
  fi
done
ls "$HERE/traces" | wc -l
