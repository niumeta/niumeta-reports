#!/bin/bash
# round 4, big lane (4 workers), second plan (lists/J1e.txt runs alongside, sharing the lane lock)
cd "$(dirname "$0")"; export LANE=big
TMO=3600 ./batch6.sh lists/G2b2.txt
TMO=900 ./lists/V6b.sh
TMO=1800 ./batch6.sh lists/G2c.txt
TMO=600 ./batch6.sh lists/RA2.txt
TMO=480 ./batch6.sh lists/C4rest.txt
