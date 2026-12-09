#!/bin/bash
# (replaces lists/02_c1_d1.sh, stopped in its first run)  C.1 #3 (D1 authorisation model), #4 (G-REC), #5 (R8-H1), #9 (N-5 overhang) and the joint review v9 additions
# R9-H1 / R9-H2 / R9-M1 on the v9 TEXT (no candidate fix is modelled): CoreV9D1Auth.  Serial.
cd "$(dirname "$0")/.."; export TMO=900
I3=TypeOK,InvAuthBound,InvNoReEnable,InvChainAlive,InvNoTransientEnd,InvNoPostEndSmallTo129
N5='NVals={6, 7, 10, 128, 129}'
R4=TypeOK,InvRecoverReachP,InvRecoverTwoDomain,InvRecoverNoDisplace
G="SunH=14 SunE=14 TMAX=112 WitBreak=TRUE ExitMay=TRUE"
# ---- joint review v9: R9-M1 (cell taken by P-i), the same through an earlier P-iii proposal, R9-H1 (forged small records)
./d1a.sh D9x_M1_cell_text       TypeOK,InvRecoverReach     "" $G
./d1a.sh D9x_M1_cell_witok      TypeOK,InvRecoverReach     "" SunH=14 SunE=14 TMAX=112
./d1a.sh D9x_M1b_cell_ownrec    TypeOK,InvRecoverReachNoA  "" $G
./d1a.sh D9x_H1_forged_small    TypeOK,InvRecoverReachNoCell "" $G SmallCap=TRUE 'FN={10}'
./d1a.sh D9x_H1_forged_small_witok TypeOK,InvRecoverReachNoCell "" SunH=14 SunE=14 TMAX=112 SmallCap=TRUE 'FN={10}'
# ---- joint review v9: R9-H2 (a) forged 129 record in the window, (b) forged d1Boot = 1 small records after graduation
./d1a.sh D9x_H2a_forged129_sunset TypeOK,InvAuthHardCap "" SunH=35 SunE=35 SmallCap=TRUE
./d1a.sh D9x_H2a_control_honest   TypeOK,InvAuthHardCap "" SunH=35 SunE=35 SmallCap=FALSE
MCEXTRA='PG == ~(act0.f /\ act0.n = 129 /\ HasAuth /\ ~Aged /\ wendAt # -1 /\ now - wendAt > 26)' ./d1a.sh D9x_H2a_forged129_grad PG "" SunH=84 SunE=84 GradMay=TRUE SmallCap=TRUE
MCEXTRA='PB == ovhF <= 26' ./d1a.sh D9x_H2b_forgedboot PB "" SunH=84 SunE=84 GradMay=TRUE SmallCap=TRUE 'FN={10}'
./d1a.sh D9x_H2b_forgedboot_max TypeOK,TrackOvh,InvAuthHardCap "" SunH=84 SunE=84 GradMay=TRUE SmallCap=TRUE 'FN={10}'
# ---- #4 G-REC (window ends at day 14; Working 10 / 129 at will; witness chain may break; Vault may exit)
./d1a.sh D9r_text_prem          $R4 "" $G
./d1a.sh D9r_text_prem_cap      $R4 "" $G SmallCap=TRUE 'FN={10}'
./d1a.sh D9r_text_prem_d2off    $R4 "" $G D2On=FALSE
./d1a.sh D9r_text_coop_fast     TypeOK,InvRecoverFast,InvRecoverReach "" SunH=14 SunE=14 TMAX=112 Coop=TRUE
./d1a.sh D9r_regbug_d2honest    TypeOK,InvRecoverTwoDomain "" $G RegBug=TRUE
./d1a.sh D9n_rec_nod2     TypeOK,InvRecoverTwoDomain "" $G RegBug=TRUE 'Mode={"rec_nod2"}'
./d1a.sh D9n_rec_noself   TypeOK,InvRecoverTwoDomain "" $G SelfOn=FALSE 'Mode={"rec_noself"}'
./d1a.sh D9n_rec_displace TypeOK,InvRecoverNoDisplace "" $G 'Mode={"rec_displace"}'
./d1a.sh D9n_rule4        TypeOK,InvRecoverReachP "" $G 'Mode={"rule4"}'
./d1a.sh D9n_rec_matured  TypeOK,InvRecoverReachP "" $G 'Mode={"rec_matured"}'
# ---- #3 negative controls
./d1a.sh D9n_v8wc_dropstuck TypeOK,InvChainAlive "" SunH=70 SunE=70 'NVals={10, 128, 129}' 'Mode={"v8wc"}'
./d1a.sh D9n_v8wc_transient TypeOK,InvNoTransientEnd "" SunH=70 SunE=70 'NVals={10, 128, 129}' 'Mode={"v8wc"}'
./d1a.sh D9n_nolatch  TypeOK,InvNoReEnable "" SunH=28 SunE=56 SmallCap=TRUE 'Mode={"nolatch"}'
./d1a.sh D9n_nodl     TypeOK,InvAuthBound  "" SunH=35 SunE=35 SmallCap=TRUE 'Mode={"nodl"}'
./d1a.sh D9n_noproof  TypeOK,InvNoPostEndSmallTo129 "" SunH=28 SunE=35 SmallCap=TRUE 'Mode={"noproof"}'
# ---- #5 R8-H1: the end of the window with Working < 129 does not force exit
for n in 10 40 128; do
  ./d1a.sh D9e_roster_n$n TypeOK,InvNoForcedExitByEnd "" SunH=14 SunE=14 TMAX=98 "NVals={$n}" WithExit=TRUE
  ./d1a.sh D9n_fix99_n$n  TypeOK,InvNoForcedExitByEnd "" SunH=14 SunE=14 TMAX=98 "NVals={$n}" WithExit=TRUE 'Mode={"fix99"}'
done
MCEXTRA='PE == ~exitOK' ./d1a.sh D9n_fix99_n10_exitday PE "" SunH=14 SunE=14 TMAX=98 'NVals={10}' WithExit=TRUE 'Mode={"fix99"}'
./d1a.sh D9e_roster_grad TypeOK,InvNoForcedExitByEnd "" SunH=70 SunE=70 TMAX=98 GradMay=TRUE WithExit=TRUE
./d1a.sh D9e_nofreeze    TypeOK,InvNoFreeze "" SunH=14 SunE=14 TMAX=112 WithExit=TRUE OtherStall=TRUE
./d1a.sh D9e_nofreeze_grad TypeOK,InvNoFreeze "" SunH=70 SunE=70 TMAX=112 GradMay=TRUE WithExit=TRUE OtherStall=TRUE
# ---- #9 N-5 overhang (height sunset / graduation before BOOT_SUNSET_ETH), REAL small act[0]
./d1a.sh D9o_ovh_coop     TypeOK,TrackOvh "" SunH=15 SunE=70 Coop=TRUE
./d1a.sh D9o_ovh_coop_n6  TypeOK,TrackOvh "" SunH=15 SunE=70 Coop=TRUE 'NVals={6, 10, 129}'
./d1a.sh D9o_ovh_nocoop   TypeOK,TrackOvh "" SunH=15 SunE=70
./d1a.sh D9o_ovh_nocoop_e30 TypeOK,TrackOvh "" SunH=15 SunE=30
./d1a.sh D9o_ovh_grad     TypeOK,TrackOvh "" SunH=70 SunE=70 GradMay=TRUE
MCEXTRA='P26 == OvhC <= 25' ./d1a.sh D9o_ovh_bound25 P26 "" SunH=15 SunE=70
MCEXTRA='P25 == OvhC <= 24' ./d1a.sh D9n_ovh_nonode10_24 P25 "" SunH=15 SunE=70
MCEXTRA='P7 == OvhC <= 7' ./d1a.sh D9o_ovh_coop_bound7 P7 "" SunH=15 SunE=70 Coop=TRUE
# ---- #3 positive (split: {6, 10, 129} / {7, 128, 129}; one wide run last)
for o in "28 35" "35 35" "42 35"; do set -- $o
  ./d1a.sh D9_auth_h$1_e$2_a        $I3 BootLatch SunH=$1 SunE=$2 TMAX=77 'NVals={6, 10, 129}'
  ./d1a.sh D9_auth_h$1_e$2_b        $I3 BootLatch SunH=$1 SunE=$2 TMAX=77 'NVals={7, 128, 129}'
  ./d1a.sh D9_auth_h$1_e$2_grad_a   $I3 BootLatch SunH=$1 SunE=$2 TMAX=77 'NVals={6, 10, 129}' GradMay=TRUE
  ./d1a.sh D9_auth_h$1_e$2_grad_b   $I3 BootLatch SunH=$1 SunE=$2 TMAX=77 'NVals={7, 128, 129}' GradMay=TRUE
  ./d1a.sh D9_auth_h$1_e$2_grad_cap $I3 BootLatch SunH=$1 SunE=$2 TMAX=77 GradMay=TRUE SmallCap=TRUE
done
./d1a.sh D9_auth_h28_e56_cap $I3 BootLatch SunH=28 SunE=56 TMAX=77 SmallCap=TRUE
TMO=1800 ./d1a.sh D9_auth_h35_e35_wide $I3 BootLatch SunH=35 SunE=35 "$N5"
echo "$(date +%H:%M:%S) NOTE lists/02b_c1_d1.sh finished" >> results.log
