#!/bin/bash
# re-runs after the state-space reductions of CoreV6WdSet (class signing): the runs that were capped before them
cd "$(dirname "$0")/.."
while pgrep -f 'lists/WS[23][.]sh' > /dev/null; do sleep 5; done
export TMO=600 LANE=small FORCE=1
INV=TypeOK,InvNoReplay,InvNoRejoin,InvBanned,InvQuorum
H3='{h1, h2, h3}'; A2='{a1, a2}'; H4='{h1, h2, h3, h4}'; A1='{a1}'; A3='{a1, a2, a3}'
./ws7.sh WS_v6_n5_t4 "$H3" "$A2" 2 3 TRUE since hash $INV 4 2
./ws7.sh WS_v6_n5_h_t4 "$H4" "$A1" 2 3 TRUE since hash $INV 4 2
