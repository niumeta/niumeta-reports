#!/bin/bash
# W108r: lists/15 right after the resume master
cd "$(dirname "$0")/.."
tail --pid=1229451 -f /dev/null
./runlist.sh lists/15_addons2.sh
