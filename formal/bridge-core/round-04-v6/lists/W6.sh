#!/bin/bash
# C.1 #1/#2/#5: resume() withdraw branch at real sizes (class-count model CoreV6Wd)
# wd6.sh <N> <T_STOP> <MAJ> <A> <HS> <Rule> [invs] [HoldMax] [VL] [AdvWd] [Fine] [HonBatch] [suffix] [Quick]
cd "$(dirname "$0")/.."
ALL=TypeOK,InvBrake,InvRelease,InvOnce
# D1 n = 129 (T_stop 44, majority 65): PARTIAL must hold for every A < majority; REMAIN must fail for A >= 44
for a in 0 1 30 43 44 64; do for hs in 44 65; do ./wd6.sh 129 44 65 $a $hs PARTIAL; done; done
for a in 44 64; do ./wd6.sh 129 44 65 $a 44 REMAIN; ./wd6.sh 129 44 65 $a 44 REMAIN TypeOK,InvHold 60 0 TRUE FALSE FALSE _hold60; done
for a in 0 43; do ./wd6.sh 129 44 65 $a 44 REMAIN; done
# void latency 1 d (RESUME-3 hard cap), fine-grained joins / leaves
for a in 44 64; do ./wd6.sh 129 44 65 $a 44 PARTIAL $ALL 10 1 TRUE TRUE FALSE _vl1_fine; done
# observation: the condition flaps while the honest signers leave one at a time (scheduler-chosen batches)
./wd6.sh 129 44 65 44 44 PARTIAL TypeOK,InvBrakeW 10 0 TRUE FALSE TRUE _batch_weak
# negative control: withdrawal does not ban (leave / re-join loop)
for a in 44 64; do ./wd6.sh 129 44 65 $a 44 NOBAN; done
./wd6.sh 129 44 65 30 44 NOBAN
# InvNoNewLever: same configuration with / without the attacker's own withdrawal (compare NEWHOLD / NEWBLK).
# CondOnce: the honest condition lasts one day at most; Quick: the honest withdrawal lands inside STOP_GRACE
for q in FALSE TRUE; do for a in 1 44 64; do for aw in TRUE FALSE; do ./wd6.sh 129 44 65 $a 44 PARTIAL TypeOK,InvBrake 12 1 $aw FALSE FALSE _lever_q${q}_aw$aw $q TRUE; done; done; done
for aw in TRUE FALSE; do ./wd6.sh 129 44 65 44 44 PARTIAL TypeOK,InvBrake 12 0 $aw FALSE FALSE _lever_vl0_qTRUE_aw$aw TRUE TRUE; done
for aw in TRUE FALSE; do ./wd6.sh 129 44 65 64 44 REMAIN TypeOK 12 1 $aw FALSE FALSE _lever_qTRUE_aw$aw TRUE TRUE; done
# C.1 #4 observation: set-changing calls of the adversary after the honest signers left (NEWCHG)
./wd6.sh 129 44 65 64 44 PARTIAL TypeOK 6 1 TRUE TRUE FALSE _chg FALSE TRUE TRUE
./wd6.sh 21 8 11 10 8 PARTIAL TypeOK 6 1 TRUE TRUE FALSE _chg FALSE TRUE TRUE
./wd6.sh 59 20 30 29 20 PARTIAL TypeOK 6 1 TRUE TRUE FALSE _chg FALSE TRUE TRUE
# D2 sizes (C.1 #5): n = 21 (8, 11), 59 (20, 30), 257 (86, 129), 385 (129, 193)
for cfg in "21 8 11 7 8 10" "59 20 30 19 20 29" "257 86 129 85 86 128" "385 129 193 128 129 192"; do set -- $cfg
  for a in 0 1 $4 $5 $6; do ./wd6.sh $1 $2 $3 $a $2 PARTIAL; done
  ./wd6.sh $1 $2 $3 $5 $2 REMAIN; ./wd6.sh $1 $2 $3 $6 $2 REMAIN; ./wd6.sh $1 $2 $3 $5 $2 NOBAN
  ./wd6.sh $1 $2 $3 $5 $2 PARTIAL $ALL 10 1 TRUE FALSE FALSE _vl1
  ./wd6.sh $1 $2 $3 $6 $2 PARTIAL $ALL 10 1 TRUE TRUE FALSE _vl1_fine
done
