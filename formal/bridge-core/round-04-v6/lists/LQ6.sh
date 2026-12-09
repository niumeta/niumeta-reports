#!/bin/bash
# C.5 #29 - #31 (and C.3 #13 at 12 h steps): CoreV6LQ
cd "$(dirname "$0")/.."
# regression: v5 graph (Ckpt 1, no TTL, no maturity fence) must give Q5_out49_fl0_d2_fence / Q5_out50 (InvNoDoom violated)
./lq6.sh L0_reg_out49 InvNoExit,InvNoDoom Ckpt=1 TTLs=0 FenceM=0 OutMax=49
./lq6.sh L0_reg_out50 InvNoExit,InvNoDoom Ckpt=1 TTLs=0 FenceM=0 OutMax=50
# #29 longest outage that is still recoverable: three fences, v6 maturity; witness on time (Delay 2) / one window late (Delay 4)
for d in 2 4; do for f in 0 1; do for o in 43 44 45 46 47 48 49 50; do ./lq6.sh L29_out${o}_fl${f}_d${d} InvNoExit,InvNoDoom Delay=$d Flood=$f OutMax=$o; done; done; done
# negative control of C.3 #13: no acceptance fence (the v5 over-estimate 28 / 26 d)
for f in 0 1; do for o in 52 54 56 57 58 60; do ./lq6.sh L29n_out${o}_fl${f}_noacc InvNoExit,InvNoDoom FenceN=0 Flood=$f OutMax=$o; done; done
# #31 Ethereum-prover outage: point of no return and exit
for f in 0 1; do for o in 54 56 66 68 69 70; do ./lq6.sh L31_eth${o}_fl${f} InvNoDoom Flood=$f EthOutMax=$o; done; done
./lq6.sh L31x_eth120_fl0 InvNoExit EthOutMax=120
./lq6.sh L31x_eth120_fl1 InvNoExit Flood=1 EthOutMax=120
# #30 forced request worst case under the v6 predicate
EXTRA= ./lq6.sh L30_D1_d2 InvServe GateL=FALSE Adv="\"D1\"" Flood=1
# #32 from the fence to the exit: a halt that never ends (depth of the InvNoExit violation = step of the exit)
./lq6.sh L32_out140_fl0 InvNoExit OutMax=140
./lq6.sh L32_out140_fl1 InvNoExit Flood=1 OutMax=140
./lq6.sh L32_out140_fl0_d4 InvNoExit OutMax=140 Delay=4
