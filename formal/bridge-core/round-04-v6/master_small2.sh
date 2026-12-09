#!/bin/bash
# round 4, small lane (4 workers), second plan; the WS list runs alongside, sharing the lane lock
cd "$(dirname "$0")"; export LANE=small
TMO=600 ./batch6.sh lists/J1f.txt
TMO=300 ./lists/BA6.sh
TMO=900 ./batch6.sh lists/J1c.txt
