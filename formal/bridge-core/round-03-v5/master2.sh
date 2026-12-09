#!/bin/bash
# round 3 serial queue #2
cd "$(dirname "$0")"
until grep -q 'MASTER1 DONE' master1.out 2>/dev/null; do sleep 15; done
bash lists/W1.txt > master2.out 2>&1
bash lists/F1.txt >> master2.out 2>&1
bash lists/BA2.txt >> master2.out 2>&1
TMO=2400 ./batch5.sh lists/M3.txt 8 5g >> master2.out 2>&1
TMO=2700 ./batch5.sh lists/M2.txt 8 5g >> master2.out 2>&1
echo "MASTER2 DONE $(date +%H:%M:%S)" >> master2.out
