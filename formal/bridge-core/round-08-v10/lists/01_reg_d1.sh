#!/bin/bash
# C.1 #15 (D1 part): CoreV10D1Auth with V10 = {} against the final CoreV9D1Auth, same constants, pairwise (v = round-7 module)
cd "$(dirname "$0")/.."; export TMO=420
I3=TypeOK,InvAuthBound,InvNoReEnable,InvChainAlive,InvNoTransientEnd,InvNoPostEndSmallTo129
R4=TypeOK,InvRecoverReachP,InvRecoverTwoDomain,InvRecoverNoDisplace
pair() { n=$1; shift; ./d1v9.sh "D10v_$n" "$@"; ./d1x.sh "D10r_$n" "$@"; }
pair H2a_control_honest TypeOK,InvAuthHardCap "" SunH=35 SunE=35
pair text_prem_exit $R4 "" SunH=14 SunE=14 TMAX=84 ExitMay=TRUE
pair text_prem_cap  $R4 "" SunH=14 SunE=14 TMAX=84 WitBreak=TRUE SmallCap=TRUE 'FN={10}'
pair text_coop_fast TypeOK,InvRecoverFast,InvRecoverReach "" SunH=14 SunE=14 TMAX=84 Coop=TRUE
pair roster_n10 TypeOK,InvNoForcedExitByEnd "" SunH=14 SunE=14 TMAX=98 'NVals={10}' WithExit=TRUE
pair auth_h28_e35_a $I3 BootLatch SunH=28 SunE=35 TMAX=70 'NVals={6, 10, 129}'
pair auth_h35_e35_grad_b $I3 BootLatch SunH=35 SunE=35 TMAX=70 'NVals={7, 128, 129}' GradMay=TRUE
pair auth_h28_e56_cap $I3 BootLatch SunH=28 SunE=56 TMAX=70 SmallCap=TRUE
pair ovh_grad TypeOK,TrackOvh "" SunH=70 SunE=70 GradMay=TRUE
pair regbug_nod2 TypeOK "" SunH=14 SunE=14 TMAX=84 WitBreak=TRUE RegBug=TRUE 'Mode={"rec_nod2"}'
pair auth_h35_e35_grad_cap $I3 BootLatch SunH=35 SunE=35 TMAX=70 GradMay=TRUE SmallCap=TRUE
echo "$(date +%H:%M:%S) NOTE lists/01_reg_d1.sh finished" >> results.log
