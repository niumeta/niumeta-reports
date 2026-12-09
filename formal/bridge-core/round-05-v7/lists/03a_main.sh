#!/bin/bash
# main model under v7 (CoreV7.tla): regression against round 4 with V7Same = FALSE, then C.1 #3 / #6 (cap 600 s per run)
cd "$(dirname "$0")/.."
TMO=600 ./batch7.sh lists/J7.txt
echo "$(date +%H:%M:%S) NOTE lists/03a_main.sh finished" >> results.log
