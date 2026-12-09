#!/bin/bash
# round 4, small lane (4 workers): one list after the other
cd "$(dirname "$0")"; export LANE=small
./lists/W6.sh; ./lists/WS.sh
./batch6.sh lists/J1b.txt; ./batch6.sh lists/J1c.txt
TMO=420 ./lists/BA6.sh; ./lists/OP6.sh; TMO=600 ./lists/LQ6.sh
