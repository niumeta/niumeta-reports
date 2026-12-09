#!/bin/bash
# usage: maxstall.sh <name> <lo> <hi> [workers] [Xmx]
# binary search for the least StallMax in [lo,hi] such that InvStall holds (params from runs/<name>/params.txt).
# prints: MAXSTALL <name> <value|>hi> and keeps the violating log of value-1 as tlc_stall_viol.log
HERE="$(cd "$(dirname "$0")" && pwd)"; name="$1"; lo="$2"; hi="$3"; w="${4:-16}"; x="${5:-8g}"
params="$(sed -E 's/stallmax=[0-9]+//' "$HERE/runs/$name/params.txt")"
ok=""
while [ "$lo" -le "$hi" ]; do
  k=$(( (lo + hi) / 2 ))
  "$HERE/mk.py" "$name" $params stallmax=$k >/dev/null
  out="$("$HERE/run.sh" "$name" "$w" "$x")"
  if echo "$out" | grep -q "InvStall is violated"; then cp "$HERE/runs/$name/tlc.log" "$HERE/runs/$name/tlc_stall_viol.log"; lo=$((k+1))
  elif echo "$out" | grep -q "No error"; then cp "$HERE/runs/$name/tlc.log" "$HERE/runs/$name/tlc_stall_ok.log"; ok=$k; hi=$((k-1))
  else echo "MAXSTALL $name ERROR at k=$k: $out"; exit 1; fi
done
if [ -n "$ok" ]; then cp "$HERE/runs/$name/tlc_stall_ok.log" "$HERE/runs/$name/tlc.log"; "$HERE/mk.py" "$name" $params stallmax=$ok >/dev/null
  echo "MAXSTALL $name = $ok  ($(grep -E 'distinct states found, 0 states left' "$HERE/runs/$name/tlc.log" | tail -1); $(grep -E '^exit=' "$HERE/runs/$name/tlc.log"))"
else echo "MAXSTALL $name > $3"; fi
