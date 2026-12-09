#!/bin/bash
# InvNoNewLever re-run with CondOnce = "one day, once" (the first version let the condition flap every other day, which
# keeps a 1-day-latency void from ever landing: an artefact of the environment, not a lever of the adversary)
cd "$(dirname "$0")/.."; export FORCE=1 LANE=small
for q in FALSE TRUE; do for a in 1 44 64; do for aw in TRUE FALSE; do ./wd6.sh 129 44 65 $a 44 PARTIAL TypeOK,InvBrake 12 1 $aw FALSE FALSE _lever_q${q}_aw$aw $q TRUE; done; done; done
for aw in TRUE FALSE; do ./wd6.sh 129 44 65 44 44 PARTIAL TypeOK,InvBrake 12 0 $aw FALSE FALSE _lever_vl0_qTRUE_aw$aw TRUE TRUE; done
for aw in TRUE FALSE; do ./wd6.sh 129 44 65 64 44 REMAIN TypeOK 12 1 $aw FALSE FALSE _lever_qTRUE_aw$aw TRUE TRUE; done
for cfg in "21 8 11 10" "59 20 30 29" "385 129 193 192"; do set -- $cfg; for aw in TRUE FALSE; do ./wd6.sh $1 $2 $3 $4 $2 PARTIAL TypeOK,InvBrake 12 1 $aw FALSE FALSE _lever_qTRUE_aw$aw TRUE TRUE; done; done
