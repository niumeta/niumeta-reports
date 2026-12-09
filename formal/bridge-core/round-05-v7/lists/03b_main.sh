#!/bin/bash
# C.1 #6: M-epoch combination and two shards + honest stop under v7 (cap 1200 s per run: bounded unless finished)
cd "$(dirname "$0")/.."
TMO=1200 ./batch7.sh lists/J7b.txt
echo "$(date +%H:%M:%S) NOTE lists/03b_main.sh finished" >> results.log
