#!/bin/bash
# 08a §6.4 的停链率、换届频率与备机数三组；末一组为脉冲周期与就绪窗，只供参考
cd "$(dirname "$0")"; gcc -O3 -march=native -o fs fault_sim.c
{ for k in 3 4 5; do for p in 1 2 3 4 5; do echo "$p 10 15 $k 20000 7"; done; done
  for k in 12 16 20; do for p in 1 2 3 4 5; do echo "$p 40 60 $k 20000 7"; done; done
  for k in 60 75 90; do for p in 1 2 3 4 5; do echo "$p 129 325 $k 4000 7"; done; done
  for e in 2 4 8 16; do for k in 3 4 5; do echo "5 10 15 $k 20000 7 $e"; done; done
  for e in 2 4 8 16; do for k in 12 16 20; do echo "5 40 60 $k 20000 7 $e"; done; done
  for e in 4 16; do for k in 60 75 90; do echo "5 129 325 $k 4000 7 $e"; done; done
  for k in 3 4 5; do for q in 20 25 30; do echo "5 10 $q $k 20000 7"; done; done
  for k in 4 5; do for p in "16 24" "8 24" "8 12" "4 8"; do echo "5 10 15 $k 20000 7 1 $p"; done; done; } | nice -n 19 xargs -P ${P:-24} -L 1 ./fs | sort -t= -k2,2V > out_fault.txt
