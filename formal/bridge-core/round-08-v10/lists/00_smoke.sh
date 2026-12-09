#!/bin/bash
# smoke + first regression lines of CoreV10D1Auth with V10 = {} (must equal CoreV9D1Auth, R7-7)
cd "$(dirname "$0")/.."; export TMO=300
R4=TypeOK,InvRecoverReachP,InvRecoverTwoDomain,InvRecoverNoDisplace
G="SunH=14 SunE=14 TMAX=84 WitBreak=TRUE"
./d1x.sh D10r_text_prem $R4 "" $G
./d1x.sh D10r_H2a_control_honest TypeOK,InvAuthHardCap "" SunH=35 SunE=35 SmallCap=FALSE
./d1x.sh D10r_ovh_nocoop TypeOK,TrackOvh "" SunH=15 SunE=70
./d1x.sh D10r_x_H1_forged_small_witok TypeOK,InvRecoverReachNoCell "" SunH=14 SunE=14 TMAX=112 SmallCap=TRUE 'FN={10}'
echo "$(date +%H:%M:%S) NOTE lists/00_smoke.sh finished" >> results.log
