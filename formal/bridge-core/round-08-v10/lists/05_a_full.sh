#!/bin/bash
# C.1 A #12 (D1 authorisation, full set), #13 (G-REC full set, no premise ghosts), #14 (overhang, every small epoch) and
# B #20 (replacement after exit).  CoreV10D1Auth, V10 = ALL.  Serial.
cd "$(dirname "$0")/.."; export TMO=900
I3=TypeOK,InvAuthBound,InvNoReEnable,InvChainAlive,InvNoTransientEnd,InvNoPostEndSmallTo129,InvAuthHardCap,InvNoForgedBySmall,InvGradHardAuth
# ---- #13 G-REC (premise of I-64 as corrected by this round: Working has stayed at 129 since t0 = T0Stay)
R13=TypeOK,InvRecoverReach,InvRecoverTwoDomain,InvRecoverNoDisplace,InvRecoverNoFoundation,InvDeadClearSafe,InvNoResurrect,InvWriteFresh,InvNoRegress,TrackRec
G="SunH=14 SunE=14 TMAX=84 WitBreak=TRUE V10=ALL"; GX="SunH=14 SunE=14 TMAX=84 ExitMay=TRUE V10=ALL"
./d1x.sh D10_13_text      $R13 "" $G T0Stay=TRUE
./d1x.sh D10_13_exit      $R13 "" $GX T0Stay=TRUE
./d1x.sh D10_13_cap       $R13 "" $G T0Stay=TRUE SmallCap=TRUE 'FN={10}'
./d1x.sh D10_13_coop_fast TypeOK,InvRecoverFast,InvRecoverReach "" SunH=14 SunE=14 TMAX=84 Coop=TRUE V10=ALL
./d1x.sh D10_13_regbug_d2honest TypeOK,InvRecoverTwoDomain,InvRecoverReach "" $G T0Stay=TRUE RegBug=TRUE
./d1x.sh D10_13_d2open_paths TypeOK,InvRecoverNoFoundation,TrackRec "" $G T0Stay=TRUE D2Closed=FALSE
./d1x.sh D10n_13_rec_nod2     TypeOK,InvRecoverTwoDomain "" $G RegBug=TRUE 'Mode={"rec_nod2"}'
./d1x.sh D10n_13_rec_noself   TypeOK,InvRecoverTwoDomain "" $G SelfOn=FALSE 'Mode={"rec_noself"}'
./d1x.sh D10n_13_rec_displace TypeOK,InvRecoverNoDisplace "" $G 'Mode={"rec_displace"}'
./d1x.sh D10n_13_rule4        TypeOK,InvRecoverReach "" $GX T0Stay=TRUE 'Mode={"rule4"}'
./d1x.sh D10n_13_rec_matured  TypeOK,InvRecoverReach "" $G T0Stay=TRUE 'Mode={"rec_matured"}'
# ---- B #20 replacement of the hot vault after the Vault has exited (D4-26)
PR='PRepl == (exited /\ act0.n = 129 /\ act0.f = 0 /\ ~Aged) => repl # -1
ProbeNoRepl == repl # -2'
MCEXTRA="$PR" ./d1x.sh D10_20_replace_after_exit TypeOK,PRepl,InvRecoverReach "" $GX T0Stay=TRUE WithRepl=TRUE
MCEXTRA="$PR" ./d1x.sh D10p_20_replace_reachable ProbeNoRepl "" $GX T0Stay=TRUE WithRepl=TRUE
MCEXTRA="$PR" ./d1x.sh D10n_20_rule4 TypeOK,PRepl "" $GX T0Stay=TRUE WithRepl=TRUE 'Mode={"rule4"}'
# ---- #14 overhang for every small epoch (also a captured one)
./d1x.sh D10_14_ovh_coop       TypeOK,TrackOvh "" SunH=15 SunE=70 Coop=TRUE V10=ALL
./d1x.sh D10_14_ovh_nocoop     TypeOK,TrackOvh "" SunH=15 SunE=70 V10=ALL
./d1x.sh D10_14_ovh_cap        TypeOK,TrackOvh,InvGradHardAuth,InvNoForgedBySmall "" SunH=15 SunE=70 V10=ALL SmallCap=TRUE 'FN={10}'
./d1x.sh D10_14_ovh_grad_cap   TypeOK,TrackOvh,InvGradHardAuth,InvNoForgedBySmall "" SunH=70 SunE=70 GradMay=TRUE V10=ALL SmallCap=TRUE 'FN={10}'
MCEXTRA='P25 == OvhC <= 25 /\ ovhF = 0' ./d1x.sh D10_14_ovh_cap_bound25 P25 "" SunH=15 SunE=70 V10=ALL SmallCap=TRUE 'FN={10}'
MCEXTRA='P24 == OvhC <= 24' ./d1x.sh D10n_14_ovh_bound24 P24 "" SunH=15 SunE=70 V10=ALL SmallCap=TRUE 'FN={10}'
MCEXTRA='P7 == OvhC <= 7' ./d1x.sh D10o_14_ovh_coop_bound7 P7 "" SunH=15 SunE=70 Coop=TRUE V10=ALL
MCEXTRA='P9 == OvhC <= 9' ./d1x.sh D10o_14_ovh_coop_bound9 P9 "" SunH=15 SunE=70 Coop=TRUE V10=ALL
MCEXTRA='PF0 == ovhF = 0' ./d1x.sh D10n_14_v9rotate_ovhF PF0 "" SunH=15 SunE=70 SmallCap=TRUE 'FN={10}' 'V10={"ord", "disp", "dead", "xsel", "d2w"}'
# ---- #12 D1 authorisation: three orders of height sunset / BOOT_SUNSET_ETH x Working sets x graduation x captured small epoch
for o in "28 35" "35 35" "42 35"; do set -- $o
  ./d1x.sh D10_12_h$1_e$2_a        $I3 BootLatch SunH=$1 SunE=$2 TMAX=70 'NVals={6, 10, 129}' V10=ALL
  ./d1x.sh D10_12_h$1_e$2_b        $I3 BootLatch SunH=$1 SunE=$2 TMAX=70 'NVals={7, 128, 129}' V10=ALL
  ./d1x.sh D10_12_h$1_e$2_grad_a   $I3 BootLatch SunH=$1 SunE=$2 TMAX=70 'NVals={6, 10, 129}' GradMay=TRUE V10=ALL
  ./d1x.sh D10_12_h$1_e$2_grad_cap $I3 BootLatch SunH=$1 SunE=$2 TMAX=70 GradMay=TRUE SmallCap=TRUE V10=ALL
done
./d1x.sh D10_12_h35_e35_grad_b $I3 BootLatch SunH=35 SunE=35 TMAX=70 'NVals={7, 128, 129}' GradMay=TRUE V10=ALL
./d1x.sh D10_12_h28_e56_cap $I3 BootLatch SunH=28 SunE=56 TMAX=70 SmallCap=TRUE V10=ALL
# the five negative controls of TLA-7 (v9 text = V10 {}: reproduced by the round-8 module) + two under the v10 contract
./d1x.sh D10n_12_v8wc_dropstuck TypeOK,InvChainAlive "" SunH=70 SunE=70 'NVals={10, 128, 129}' 'Mode={"v8wc"}'
./d1x.sh D10n_12_v8wc_transient TypeOK,InvNoTransientEnd "" SunH=70 SunE=70 'NVals={10, 128, 129}' 'Mode={"v8wc"}'
./d1x.sh D10n_12_nolatch  TypeOK,InvNoReEnable "" SunH=28 SunE=56 SmallCap=TRUE 'Mode={"nolatch"}'
./d1x.sh D10n_12_nodl     TypeOK,InvAuthBound  "" SunH=35 SunE=35 SmallCap=TRUE 'Mode={"nodl"}'
./d1x.sh D10n_12_noproof  TypeOK,InvNoPostEndSmallTo129 "" SunH=28 SunE=35 SmallCap=TRUE 'Mode={"noproof"}'
./d1x.sh D10n_12_nodl_v10    TypeOK,InvAuthBound  "" SunH=35 SunE=35 SmallCap=TRUE 'Mode={"nodl"}' V10=ALL
./d1x.sh D10n_12_nolatch_v10 TypeOK,InvNoReEnable "" SunH=28 SunE=56 Cap129=TRUE 'FN={10}' 'Mode={"nolatch"}' V10=ALL
echo "$(date +%H:%M:%S) NOTE lists/05_a_full.sh finished" >> results.log
