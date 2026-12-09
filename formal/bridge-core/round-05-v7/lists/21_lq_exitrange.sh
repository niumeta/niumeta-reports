#!/bin/bash
# C.5 #27: the EARLIEST exit past the fences is the length of the counterexample of InvNoExit (71 states = 35 d for a halt,
# 113 = 56 d for a prover outage), not TLC's "depth of the search" printed with it (84 / 126; round 4 read that number).
# The LATEST exit under a continuing halt / prover outage: bound on the consecutive outage steps before the exit.
cd "$(dirname "$0")/.."; export FORCE=1 TMO=300 EXTRA=
export MCEXTRA='OutLE69 == out <= 69
OutLE70 == out <= 70
OutLE76 == out <= 76
OutLE82 == out <= 82
OutLE83 == out <= 83
OutLE84 == out <= 84
EoLE111 == eo <= 111
EoLE112 == eo <= 112
EoLE118 == eo <= 118
EoLE124 == eo <= 124
EoLE125 == eo <= 125
EoLE126 == eo <= 126'
for k in 69 70 76 82 83 84; do ./lq7.sh L7y_out140_fl0_le$k OutLE$k OutMax=140; done
for k in 70 83 84; do ./lq7.sh L7y_out140_fl0_d4_le$k OutLE$k OutMax=140 Delay=4; done
for k in 111 112 118 124 125 126; do ./lq7.sh L7y_eth140_fl0_le$k EoLE$k EthOutMax=140; done
for k in 112 125 126; do ./lq7.sh L7y_eth140_fl1_le$k EoLE$k EthOutMax=140 Flood=1; done
echo "$(date +%H:%M:%S) NOTE lists/21_lq_exitrange.sh finished" >> results.log
