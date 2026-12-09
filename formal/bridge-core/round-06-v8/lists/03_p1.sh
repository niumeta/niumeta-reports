#!/bin/bash
# PRIORITY 1: C.2 #22 at real size (CoreV8Wd), #17 small n (mechanism), regression of the K-1 set under the v8 rule; #25.
cd "$(dirname "$0")/.."; export TMO=900
INV=TypeOK,InvNoNewLever,InvBrake,InvRelease,InvOnce
V8I=$INV,InvBelow,InvNoAdvEnd
# ---- #22 negative controls ----
./wd8.sh M8n_v7_n129_hs43_a1   129 44 65 1 43 24 1 1 V7 since TypeOK,InvNoAdvEnd v7
./wd8.sh M8n_v7_n129_hs30_a14  129 44 65 14 30 24 1 1 V7 since TypeOK,InvNoAdvEnd v7
./wd8.sh M8n_v7_n21_hs7_a1     21 8 11 1 7 24 1 1 V7 since TypeOK,InvNoAdvEnd v7
./wd8.sh T8n_v7nb_n129_a65     129 44 65 65 44 24 1 1 V7 since TypeOK,InvNoTraceless v7nb
./wd8.sh T8n_v8nb_n129_a67     129 44 65 67 44 24 1 1 V7 since TypeOK,InvNoTraceless v8nb
# ---- #22 v8: mixed quorum, D1 ----
for a in 1 43; do ./wd8.sh M8_v8_n129_hs43_a$a 129 44 65 $a 43 24 1 1 V7 since $V8I,InvNoAdvEndAny v8; done
./wd8.sh M8_v8_n129_hs43_a1_fine 129 44 65 1 43 24 1 1 V7 since $V8I,InvNoAdvEndAny v8 Fine=TRUE
./wd8.sh M8_v8_n129_hs43_a43_fine 129 44 65 43 43 24 1 1 V7 since $V8I,InvNoAdvEndAny v8 Fine=TRUE
./wd8.sh M8_v8_n129_hs43_a44 129 44 65 44 43 24 1 1 V7 since $V8I v8
./wd8.sh M8o_v8_n129_hs43_a44_any 129 44 65 44 43 24 1 1 V7 since TypeOK,InvNoAdvEndAny v8
./wd8.sh M8_v8_n129_hs43_a64 129 44 65 64 43 24 1 1 V7 since $V8I v8
for a in 14 30; do ./wd8.sh M8_v8_n129_hs30_a$a 129 44 65 $a 30 24 1 1 V7 since $V8I,InvNoAdvEndAny v8; done
./wd8.sh M8_v8_n129_hs30_a31 129 44 65 31 30 24 1 1 V7 since $V8I v8
./wd8.sh M8o_v8_n129_hs30_a31_any 129 44 65 31 30 24 1 1 V7 since TypeOK,InvNoAdvEndAny v8
./wd8.sh M8_v8_n129_hs30_a43 129 44 65 43 30 24 1 1 V7 since $V8I v8
# M epochs: honest quorum (brake) and mixed quorum
./wd8.sh M8_v8_n129_hs44_a65 129 44 65 65 44 24 1 1 V7 since TypeOK,InvBrake,InvBelow,InvNoAdvEnd,InvNoAdvEndAny,InvNoTraceless v8
./wd8.sh M8_v8_n129_hs43_a65 129 44 65 65 43 24 1 1 V7 since TypeOK,InvBelow,InvNoAdvEnd,InvNoTraceless v8
./wd8.sh M8_v8_n129_hs42_a87 129 44 65 87 42 24 1 1 V7 since TypeOK,InvBelow,InvNoAdvEnd,InvNoTraceless v8
./wd8.sh T8_v8_n129_a88_tl2  129 44 65 88 41 24 1 1 V7 since TypeOK,InvBelow,InvNoAdvEnd,InvNoTraceless v8 TLMAX=2
./wd8.sh T8o_v8_n129_a88_tl1 129 44 65 88 41 24 1 1 V7 since TypeOK,InvNoTraceless v8 TLMAX=1
./wd8.sh T8_v8_n129_a65_fine 129 44 65 65 44 4 1 1 V7 since TypeOK,InvBrake,InvBelow,InvNoAdvEnd,InvNoTraceless v8 Fine=TRUE CondMax=6
# D2
./wd8.sh M8_v8_n21_hs7_a1  21 8 11 1 7 24 1 1 V7 since $V8I,InvNoAdvEndAny v8 Fine=TRUE
./wd8.sh M8_v8_n21_hs7_a7  21 8 11 7 7 24 1 1 V7 since $V8I,InvNoAdvEndAny v8 Fine=TRUE
./wd8.sh M8_v8_n21_hs7_a10 21 8 11 10 7 24 1 1 V7 since $V8I v8 Fine=TRUE
./wd8.sh M8_v8_n59_hs19_a1  59 20 30 1 19 24 1 1 V7 since $V8I,InvNoAdvEndAny v8
./wd8.sh M8_v8_n59_hs19_a19 59 20 30 19 19 24 1 1 V7 since $V8I,InvNoAdvEndAny v8
./wd8.sh M8_v8_n59_hs19_a29 59 20 30 29 19 24 1 1 V7 since $V8I v8
# ---- regression of the round-5 K-1 set (honest quorum) under the v8 rule; v7 rule = round-5 state counts ----
for a in 1 43 44 64; do for vl in 1 6; do
  ./wd8.sh W8r_v7_n129_a${a}_vl$vl 129 44 65 $a 44 24 1 $vl V7 since $INV v7
  ./wd8.sh W8_v8_n129_a${a}_vl$vl  129 44 65 $a 44 24 1 $vl V7 since $V8I,InvNoAdvEndAny v8
done; done
./wd8.sh W8_v8_n129_a44_vl23 129 44 65 44 44 24 1 23 V7 since $V8I v8
./wd8.sh W8_v8_n129_a44_vl1_fine 129 44 65 44 44 24 1 1 V7 since $V8I,InvNoAdvEndAny v8 Fine=TRUE
./wd8.sh W8_v8_n129_a64_spd4_fine 129 44 65 64 44 4 1 1 V7 since $V8I v8 Fine=TRUE CondMax=6
for na in "21 8 11 10" "59 20 30 29" "257 86 129 128" "385 129 193 192"; do set -- $na
  ./wd8.sh W8_v8_n$1_a$4_vl1 $1 $2 $3 $4 $2 24 1 1 V7 since $V8I,InvNoAdvEndAny v8
done
./wd8.sh W8_v8_n21_a10_spd4_fine 21 8 11 10 8 4 1 1 V7 since $V8I v8 Fine=TRUE CondMax=6
# ---- #25 RESUME-3: void latency 11 h holds / 12 h fails ("attacker starts first"; reason of any length) ----
./wd8.sh W8r_v8_n129_a44_vl11_cm1 129 44 65 44 44 24 1 11 V7 voidable $V8I v8 CondMax=1
./wd8.sh W8rn_v8_n129_a44_vl12_cm1 129 44 65 44 44 24 1 12 V7 voidable TypeOK,InvNoNewLever v8 CondMax=1
./wd8.sh W8r_v8_n129_a64_vl11_cm1 129 44 65 64 44 24 1 11 V7 voidable $V8I v8 CondMax=1
./wd8.sh W8r_v8_n129_a44_vl11_cm3 129 44 65 44 44 24 1 11 V7 voidable $V8I v8 CondMax=3
# ---- #17 small n (D1 window epochs; BFT thresholds), single-seat joins / leaves ----
sm() { n=$1; ta=$(( n - (n - 1) / 3 )); ts=$(( n / 3 + 1 )); mj=$(( n / 2 + 1 ))
  for a in $(( n - ta )) $(( ts - 1 )); do   # h (and b when it exists): the attacker cannot stop
    ./wd8.sh S8_n${n}_a${a}_hb $n $ts $mj $a $ts 24 1 1 V7 since $V8I,InvAdvNoStop,InvNoAdvEndAny v8 Fine=TRUE; done
  am=$(( (n - 1) / 2 ))                      # m: T_stop <= a, 2a < n
  ./wd8.sh S8_n${n}_a${ts}_m $n $ts $mj $ts $ts 24 1 1 V7 since $V8I v8 Fine=TRUE
  [ $am -gt $ts ] && ./wd8.sh S8_n${n}_a${am}_m $n $ts $mj $am $ts 24 1 1 V7 since $V8I v8 Fine=TRUE
  if [ $(( n % 2 )) -eq 0 ]; then            # tie a = n/2 (text: class m): honest cannot void
    ./wd8.sh S8t_n${n}_a$(( n / 2 ))_tie $n $ts $mj $(( n / 2 )) $ts 24 1 1 V7 since TypeOK,InvRelease v8 Fine=TRUE
    ./wd8.sh S8_n${n}_a$(( n / 2 ))_tie_brake $n $ts $mj $(( n / 2 )) $ts 24 1 1 V7 since TypeOK,InvBrake,InvBelow,InvNoAdvEnd v8 Fine=TRUE; fi
  aM=$(( n - ts ))                           # largest a that leaves an honest stop quorum (M)
  ./wd8.sh S8_n${n}_a${aM}_M $n $ts $mj $aM $ts 24 1 1 V7 since TypeOK,InvBrake,InvBelow,InvNoAdvEnd v8 Fine=TRUE
  # mixed quorum in the small epoch: hs = T_stop - 1, attacker 1 (and = hs)
  ./wd8.sh S8_n${n}_mix_a1 $n $ts $mj 1 $(( ts - 1 )) 24 1 1 V7 since $V8I,InvNoAdvEndAny v8 Fine=TRUE
  ./wd8.sh S8n_n${n}_mix_a1_v7 $n $ts $mj 1 $(( ts - 1 )) 24 1 1 V7 since TypeOK,InvNoAdvEnd v7 Fine=TRUE
}
for n in 7 9 10 12 13 20 40 128; do sm $n; done
echo "$(date +%H:%M:%S) NOTE lists/03_p1.sh finished" >> results.log
