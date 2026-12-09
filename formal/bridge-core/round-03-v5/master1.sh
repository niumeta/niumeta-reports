#!/bin/bash
# round 3 serial queue #1 (every run takes the same flock in gen5.sh / run5.sh)
cd "$(dirname "$0")"
bash lists/W1.txt > master1.out 2>&1
bash lists/C15.txt >> master1.out 2>&1
./batch5.sh lists/M1.txt 8 5g >> master1.out 2>&1
bash lists/Q1.txt >> master1.out 2>&1
echo "MASTER1 DONE $(date +%H:%M:%S)" >> master1.out
