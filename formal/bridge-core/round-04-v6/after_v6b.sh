#!/bin/bash
# big lane: the four-honest-stop witness run and the maxalive closure attempts, once the C.2 list is through
cd "$(dirname "$0")"; export LANE=big
until grep -q 'GEN CoreV6VetoCap C8r_veto6_lag26_re47 ' results.log; do sleep 10; done
TMO=900 ./batch6.sh lists/J1g.txt
TMO=1200 ./batch6.sh lists/G4m.txt
