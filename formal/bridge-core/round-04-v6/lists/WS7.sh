#!/bin/bash
# re-run of the v6-text configuration after the garbage collection of dead signatures (CoreV6WdSet)
cd "$(dirname "$0")/.."
export TMO=300 LANE=small FORCE=1
INV=TypeOK,InvNoReplay,InvNoRejoin,InvBanned,InvQuorum
until grep -q 'GEN CoreV6WdSet WS_seq_seq_n5_t4_nolag ' results.log; do sleep 10; done
./ws8.sh WS_v6_n5_s '{h1, h2, h3}' '{a1, a2}' 2 3 TRUE since hash $INV 3 2 1 TRUE
./ws8.sh WS_v6_n5_s_nolag '{h1, h2, h3}' '{a1, a2}' 2 3 TRUE since hash $INV 3 2 1 FALSE
