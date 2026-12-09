#!/bin/bash
cd 〈源机器数据盘〉/p3; . ../../env.sh; blind-air sec
for par in "2 108" "3 72"; do set -- $par; for c in "ristretto vec0.txt" "ecgfp5"; do for th in 1 4 8; do echo "## $c lb=$1 q=$2 th=$th"; LB=$1 Q=$2 REPS=11 RAYON_NUM_THREADS=$th nice -n 19 taskset -c 40-$((39+th)) /usr/bin/time -f "TIMEV wall=%e rss_kb=%M" blind-air $c 2>&1; done; done; done
taskset -c 40 member; uptime; echo ALLDONE
