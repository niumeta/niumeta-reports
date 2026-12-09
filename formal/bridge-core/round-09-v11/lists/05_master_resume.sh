#!/bin/bash
# W108r resume master: the lists of round 9 that had not run when the first agent stopped (serial; one JVM at a time)
cd "$(dirname "$0")/.."
for l in 01b_c1_pii_resume 02_c1_vo 03_c1_piii 04_c1_rest; do ./runlist.sh lists/$l.sh; done
echo "$(date +%H:%M:%S) NOTE lists/05_master_resume.sh finished" >> results.log
