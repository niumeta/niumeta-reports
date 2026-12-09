#!/bin/bash
# PRIORITY 3 (appendix C.1): main model.  (a) CoreV8 with MixEnd = FALSE must equal CoreV7 (R8_*: round-5 state counts);
# MixEnd = TRUE = the R7-M2 lever at the type level (M8x_*).  (b) the 16 items of ../v7/lists/C4b.txt: v7 baseline
# (MixEnd = FALSE); when a baseline FINISHES inside the cap, the same item is run again with MixEnd = TRUE ("_mix").
# (c) the main-model ones of the 6 unlisted items.  Caps: 150 s per run (M8a: 300 s).  Replaces 05_c1.sh (never started).
cd "$(dirname "$0")/.."
TMO=300 ./batch8.sh lists/M8a.txt
while IFS=';' read -r name mode params; do
  name="$(echo $name)"; [ -z "$name" ] && continue
  echo "$name ; check ; $params" > "lists/tmp/$name.txt"
  TMO=150 ./batch8.sh "lists/tmp/$name.txt"
  if grep -E "CHECK $name \| (Model checking completed|Error: Invariant|Temporal)" results.log >/dev/null; then
    echo "${name}_mix ; check ; $params mixend=TRUE" > "lists/tmp/${name}_mix.txt"
    TMO=150 ./batch8.sh "lists/tmp/${name}_mix.txt"
  fi
done < ../v7/lists/C4b.txt
TMO=150 ./batch8.sh lists/M8u.txt
echo "$(date +%H:%M:%S) NOTE lists/05b_c1.sh finished" >> results.log
