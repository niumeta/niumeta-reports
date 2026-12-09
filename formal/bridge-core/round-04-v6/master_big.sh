#!/bin/bash
# round 4, big lane (4 workers): after lists/J1d.txt (already running)
cd "$(dirname "$0")"; export LANE=big
while pgrep -f 'batch6.sh lists/J1d.tx[t]' > /dev/null; do sleep 5; done
TMO=1200 ./lists/V6.sh
TMO=3600 ./batch6.sh lists/G2b2.txt
TMO=3600 ./batch6.sh lists/G2c.txt
TMO=600 ./batch6.sh lists/RA2.txt
TMO=480 ./batch6.sh lists/C4rest.txt
