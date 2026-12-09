#!/bin/bash
# re-run of WS_v6_n5_t4 (its WS2 attempt collided with the clean-up of a stopped run in the same directory)
cd "$(dirname "$0")/.."
while pgrep -f 'lists/WS2[.]sh' > /dev/null; do sleep 5; done
export TMO=360 LANE=small FORCE=1
./ws7.sh WS_v6_n5_t4 '{h1, h2, h3}' '{a1, a2}' 2 3 TRUE since hash TypeOK,InvNoReplay,InvNoRejoin,InvBanned,InvQuorum 4 2
