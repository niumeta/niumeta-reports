#!/bin/bash
# K-3 without forgery: the anchor reaches the unbonding age only if the witness is >= 4 days late after a 27-day outage
cd "$(dirname "$0")/.."; export LANE=small TMO=300 FORCE=1
until grep -q 'GEN CoreV6BA B22_pv2_nottl_T ' results.log; do sleep 10; done
./ba6.sh B6n_nottl_wl4 InvUnbondM HaltMax=30 WLag=4 TTL=0
./ba6.sh B6_ttl_wl4 InvUnbondM,InvBAStall HaltMax=30 WLag=4
./ba6.sh B6_matured_nottl_wl4 InvUnbondM HaltMax=30 WLag=4 TTL=0 TauBase=matured
./ba6.sh B6_ttl_nomatfence_wl4 InvUnbondM HaltMax=30 WLag=4 MatFence=0
