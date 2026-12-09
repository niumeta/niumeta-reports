#!/bin/bash
# fill-in points for C.5 #29 / #31
cd "$(dirname "$0")/.."; export LANE=small TMO=300
for o in 50 51; do ./lq6.sh L29n_out${o}_fl0_noacc InvNoExit,InvNoDoom FenceN=0 OutMax=$o; done
for o in 46 47 48; do ./lq6.sh L29n_out${o}_fl1_noacc InvNoExit,InvNoDoom FenceN=0 Flood=1 OutMax=$o; done
for o in 57 58; do ./lq6.sh L31_eth${o}_fl1 InvNoDoom Flood=1 EthOutMax=$o; done
