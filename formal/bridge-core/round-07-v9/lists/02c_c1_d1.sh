#!/bin/bash
# (replaces lists/02b_c1_d1.sh; its R9 probes had finished)  C.1 #4 (G-REC), #5 (R8-H1), #9 (N-5 overhang), #3 (D1
# authorisation), CoreV9D1Auth on the v9 text.  G-REC runs: TMAX = 84, witness breaks OR Vault exit per run.  Serial.
cd "$(dirname "$0")/.."; export TMO=600
I3=TypeOK,InvAuthBound,InvNoReEnable,InvChainAlive,InvNoTransientEnd,InvNoPostEndSmallTo129
R4=TypeOK,InvRecoverReachP,InvRecoverTwoDomain,InvRecoverNoDisplace
G="SunH=14 SunE=14 TMAX=84 WitBreak=TRUE"
GX="SunH=14 SunE=14 TMAX=84 ExitMay=TRUE"
# ---- #4 positive (premised I-64: no honest proposal was kept out by an occupied cell or by k* > act[0].k)
./d1a.sh D9r_text_prem          $R4 "" $G
./d1a.sh D9r_text_prem_exit     $R4 "" $GX
./d1a.sh D9r_text_prem_cap      $R4 "" $G SmallCap=TRUE 'FN={10}'
./d1a.sh D9r_text_coop_fast     TypeOK,InvRecoverFast,InvRecoverReach "" SunH=14 SunE=14 TMAX=84 Coop=TRUE
./d1a.sh D9r_regbug_d2honest    TypeOK,InvRecoverTwoDomain "" $G RegBug=TRUE
# ---- #4 negative controls
./d1a.sh D9n_rec_nod2     TypeOK,InvRecoverTwoDomain "" $G RegBug=TRUE 'Mode={"rec_nod2"}'
./d1a.sh D9n_rec_noself   TypeOK,InvRecoverTwoDomain "" $G SelfOn=FALSE 'Mode={"rec_noself"}'
./d1a.sh D9n_rec_displace TypeOK,InvRecoverNoDisplace "" $G 'Mode={"rec_displace"}'
./d1a.sh D9n_rule4        TypeOK,InvRecoverReachP "" $GX 'Mode={"rule4"}'
./d1a.sh D9n_rec_matured  TypeOK,InvRecoverReachP "" $G 'Mode={"rec_matured"}'
# R9-M1 in the shape the review describes: Working STAYS at 129, the witness chain broke before the 129 record matured
MCEXTRA='PM1 == (t0 >= 0 /\ ~blkK /\ w = 129 /\ head.n = 129 /\ prev.n = 129 /\ mh.n < 129 /\ ~wit) => now <= t0 + REXEC' ./d1a.sh D9x_M1_cell_stay129 PM1 "" $G
# ---- #5 R8-H1: the end of the window with Working < 129 does not force exit
for n in 10 40 128; do
  ./d1a.sh D9e_roster_n$n TypeOK,InvNoForcedExitByEnd "" SunH=14 SunE=14 TMAX=98 "NVals={$n}" WithExit=TRUE
  ./d1a.sh D9n_fix99_n$n  TypeOK,InvNoForcedExitByEnd "" SunH=14 SunE=14 TMAX=98 "NVals={$n}" WithExit=TRUE 'Mode={"fix99"}'
done
MCEXTRA='PE == ~exitOK' ./d1a.sh D9n_fix99_n10_exitday PE "" SunH=14 SunE=14 TMAX=98 'NVals={10}' WithExit=TRUE 'Mode={"fix99"}'
./d1a.sh D9e_roster_grad TypeOK,InvNoForcedExitByEnd "" SunH=70 SunE=70 TMAX=84 GradMay=TRUE WithExit=TRUE
./d1a.sh D9e_nofreeze    TypeOK,InvNoFreeze "" SunH=14 SunE=14 TMAX=98 WithExit=TRUE OtherStall=TRUE
./d1a.sh D9e_nofreeze_grad TypeOK,InvNoFreeze "" SunH=70 SunE=70 TMAX=98 GradMay=TRUE WithExit=TRUE OtherStall=TRUE
# ---- #9 N-5 overhang (height sunset / graduation before BOOT_SUNSET_ETH), REAL small act[0]
./d1a.sh D9o_ovh_coop     TypeOK,TrackOvh "" SunH=15 SunE=70 Coop=TRUE
./d1a.sh D9o_ovh_coop_n6  TypeOK,TrackOvh "" SunH=15 SunE=70 Coop=TRUE 'NVals={6, 10, 129}'
./d1a.sh D9o_ovh_nocoop   TypeOK,TrackOvh "" SunH=15 SunE=70
./d1a.sh D9o_ovh_nocoop_e30 TypeOK,TrackOvh "" SunH=15 SunE=30
./d1a.sh D9o_ovh_grad     TypeOK,TrackOvh "" SunH=70 SunE=70 GradMay=TRUE
MCEXTRA='P26 == OvhC <= 25' ./d1a.sh D9o_ovh_bound25 P26 "" SunH=15 SunE=70
MCEXTRA='P25 == OvhC <= 24' ./d1a.sh D9n_ovh_nonode10_24 P25 "" SunH=15 SunE=70
MCEXTRA='P7 == OvhC <= 7' ./d1a.sh D9o_ovh_coop_bound7 P7 "" SunH=15 SunE=70 Coop=TRUE
# ---- #3 negative controls
./d1a.sh D9n_v8wc_dropstuck TypeOK,InvChainAlive "" SunH=70 SunE=70 'NVals={10, 128, 129}' 'Mode={"v8wc"}'
./d1a.sh D9n_v8wc_transient TypeOK,InvNoTransientEnd "" SunH=70 SunE=70 'NVals={10, 128, 129}' 'Mode={"v8wc"}'
./d1a.sh D9n_nolatch  TypeOK,InvNoReEnable "" SunH=28 SunE=56 SmallCap=TRUE 'Mode={"nolatch"}'
./d1a.sh D9n_nodl     TypeOK,InvAuthBound  "" SunH=35 SunE=35 SmallCap=TRUE 'Mode={"nodl"}'
./d1a.sh D9n_noproof  TypeOK,InvNoPostEndSmallTo129 "" SunH=28 SunE=35 SmallCap=TRUE 'Mode={"noproof"}'
# ---- #3 positive: three orders of height sunset / BOOT_SUNSET_ETH; Working sets {6, 10, 129} and {7, 128, 129}
for o in "28 35" "35 35" "42 35"; do set -- $o
  ./d1a.sh D9_auth_h$1_e$2_a        $I3 BootLatch SunH=$1 SunE=$2 TMAX=70 'NVals={6, 10, 129}'
  ./d1a.sh D9_auth_h$1_e$2_b        $I3 BootLatch SunH=$1 SunE=$2 TMAX=70 'NVals={7, 128, 129}'
  ./d1a.sh D9_auth_h$1_e$2_grad_a   $I3 BootLatch SunH=$1 SunE=$2 TMAX=70 'NVals={6, 10, 129}' GradMay=TRUE
  ./d1a.sh D9_auth_h$1_e$2_grad_cap $I3 BootLatch SunH=$1 SunE=$2 TMAX=70 GradMay=TRUE SmallCap=TRUE
done
./d1a.sh D9_auth_h35_e35_grad_b $I3 BootLatch SunH=35 SunE=35 TMAX=70 'NVals={7, 128, 129}' GradMay=TRUE
./d1a.sh D9_auth_h28_e56_cap $I3 BootLatch SunH=28 SunE=56 TMAX=70 SmallCap=TRUE
echo "$(date +%H:%M:%S) NOTE lists/02c_c1_d1.sh finished" >> results.log
