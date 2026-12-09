#!/bin/bash
# round 3 serial queue #3 (replaces the tail of master2.sh)
cd "$(dirname "$0")"
TMO=2700 ./batch5.sh lists/M6.txt 8 5g > master3.out 2>&1
echo "MASTER3 DONE $(date +%H:%M:%S)" >> master3.out
