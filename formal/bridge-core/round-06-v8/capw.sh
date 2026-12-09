#!/bin/bash
# one waiting step for the rest of lists/03_p1.sh: M / tie_brake runs of the small-n series are stopped after 40 s (they do
# not finish at 1 h steps; see lists/13_smallM.sh), the other n = 40 / 128 runs after 240 s
HERE="$(cd "$(dirname "$0")" && pwd)"
cur=$(ps -eo args | awk '/java .*tlc2.TLC/ && !/awk/ && !/timeout/ {for(i=1;i<=NF;i++) if($i=="-config") print $(i+1); exit}')
if [[ "$cur" =~ ^MC_S8t?_n[0-9]+_a[0-9]+_(M|tie_brake)\.cfg$ ]]; then "$HERE/capre.sh" 40 '^S8t?_n[0-9]+_a[0-9]+_(M|tie_brake)$' 'does not finish at 1 h steps; 6 h-step run in lists/13_smallM.sh' | tail -2
else "$HERE/capre.sh" 240 '^S8t?n?_n(128|40)_' 'cap 240 s, queue time' | tail -2; fi
