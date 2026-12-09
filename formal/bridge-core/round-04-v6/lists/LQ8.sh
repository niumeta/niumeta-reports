#!/bin/bash
# C.5 #31: exit boundary by the round-3 method (longest prover outage without exit)
cd "$(dirname "$0")/.."; export LANE=small TMO=300
for o in 108 110 111 112; do ./lq6.sh L31y_eth${o}_fl0 InvNoExit EthOutMax=$o; done
for o in 84 86 87 88; do ./lq6.sh L31y_eth${o}_fl1 InvNoExit Flood=1 EthOutMax=$o; done
