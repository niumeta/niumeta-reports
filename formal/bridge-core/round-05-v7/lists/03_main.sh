#!/bin/bash
# main model under v7 (CoreV7.tla): regression against round 4 with V7Same = FALSE, then C.1 #3 / #6
cd "$(dirname "$0")/.."
TMO=900 ./batch7.sh lists/J7.txt
TMO=1800 ./batch7.sh lists/J7b.txt
echo "$(date +%H:%M:%S) NOTE lists/03_main.sh finished" >> results.log
