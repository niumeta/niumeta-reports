#!/bin/bash
# lever runs once more (the attacker's co-signature of the honest withdrawal is now gated by AdvWd as well), and the
# C.1 #4 counters for n = 21 / 59 with a condition that may come back (CondOnce = FALSE), as in the n = 129 run
cd "$(dirname "$0")/.."; export FORCE=1 LANE=small
for q in FALSE TRUE; do for a in 1 44 64; do for aw in TRUE FALSE; do ./wd6.sh 129 44 65 $a 44 PARTIAL TypeOK,InvBrake 12 1 $aw FALSE FALSE _lever_q${q}_aw$aw $q TRUE; done; done; done
for aw in TRUE FALSE; do ./wd6.sh 129 44 65 44 44 PARTIAL TypeOK,InvBrake 12 0 $aw FALSE FALSE _lever_vl0_qTRUE_aw$aw TRUE TRUE; done
for aw in TRUE FALSE; do ./wd6.sh 129 44 65 64 44 REMAIN TypeOK 12 1 $aw FALSE FALSE _lever_qTRUE_aw$aw TRUE TRUE; done
for cfg in "21 8 11 10" "59 20 30 29" "385 129 193 192"; do set -- $cfg; for aw in TRUE FALSE; do ./wd6.sh $1 $2 $3 $4 $2 PARTIAL TypeOK,InvBrake 12 1 $aw FALSE FALSE _lever_qTRUE_aw$aw TRUE TRUE; done; done
./wd6.sh 21 8 11 10 8 PARTIAL TypeOK 6 1 TRUE TRUE FALSE _chg FALSE FALSE TRUE
./wd6.sh 59 20 30 29 20 PARTIAL TypeOK 6 1 TRUE TRUE FALSE _chg FALSE FALSE TRUE
