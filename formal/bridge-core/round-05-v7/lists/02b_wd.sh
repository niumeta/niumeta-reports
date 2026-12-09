#!/bin/bash
# remainder of lists/02_wd.sh (stopped by PID, see results.log NOTE): C.1 #3 #4 #5, CoreV7Wd.  D1: n 129, T_stop 44, majority 65.
cd "$(dirname "$0")/.."; export FORCE=1
INV=TypeOK,InvNoNewLever,InvBrake,InvRelease,InvOnce
export TMO=600
# (2) v6 binding (stopSetHash): one-seat joins / leaves restart the collection; 6 h steps (GRACE 4 steps)
./wd.sh W7n_V6hash_n129_a64_spd4_fine 129 44 65 64 44 4 1 1 V6 since TypeOK,InvNoNewLever TRUE TRUE
./wd.sh W7n_V6hash_n129_a64_spd4_fine_release 129 44 65 64 44 4 1 1 V6 since TypeOK,InvRelease TRUE TRUE
# ---- v7 (one step = 1 h; HOLD 1 h) ----
for a in 1 43 44 64; do for vl in 1 2 6 23; do
  ./wd.sh W7_V7_n129_a${a}_h1_vl${vl} 129 44 65 $a 44 24 1 $vl V7 since $INV
done; done
for a in 44 64; do for vl in 1 6; do
  ./wd.sh W7_SEQ2_n129_a${a}_h1_vl${vl} 129 44 65 $a 44 24 1 $vl SEQ2 since $INV
done; done
for vl in 1 6; do
  ./wd.sh W7_V7_n129_a44_h1_vl${vl}_cl_prestart 129 44 65 44 44 24 1 $vl V7 since TypeOK,InvNoTraceCL TRUE FALSE TRUE
  ./wd.sh W7_V7_n129_a44_h1_vl${vl}_cl_noprestart 129 44 65 44 44 24 1 $vl V7 since TypeOK,InvNoTraceCL TRUE FALSE FALSE
done
for cfg in "21 8 11 10" "21 8 11 8" "59 20 30 29" "257 86 129 128" "385 129 193 192" "385 129 193 129"; do set -- $cfg
  for vl in 1 6; do ./wd.sh W7_V7_n$1_a$4_h1_vl${vl} $1 $2 $3 $4 $2 24 1 $vl V7 since $INV; done
done
# ---- one-seat joins / leaves (Fine), 6 h steps; capped ----
for a in 44 64; do for vl in 1 3; do
  ./wd.sh W7_V7_n129_a${a}_spd4_vl${vl}_fine 129 44 65 $a 44 4 1 $vl V7 since $INV,InvNoReset TRUE TRUE TRUE 6 TRUE
done; done
./wd.sh W7_V7_n21_a10_spd4_vl1_fine 21 8 11 10 8 4 1 1 V7 since $INV,InvNoReset TRUE TRUE TRUE 6 TRUE
export TMO=300
./wd.sh W7n_V6hash_n129_a64_spd4_rst_inv 129 44 65 64 44 4 1 1 V6 since TypeOK,InvNoReset TRUE TRUE TRUE 6 TRUE
./wd.sh W7n_V6hash_n21_a10_spd4_rst 21 8 11 10 8 4 1 1 V6 since TypeOK TRUE TRUE TRUE 6 TRUE
echo "$(date +%H:%M:%S) NOTE lists/02b_wd.sh finished" >> results.log
