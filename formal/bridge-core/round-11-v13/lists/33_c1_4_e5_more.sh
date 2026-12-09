#!/bin/bash
# C.1 #4 follow-up: D13_4_e5_3 of list 31 stopped at InvFbNotPastHead (a lingering execution co-signature given before the new
# 129 head was committed is used after it - the rule (ii') is evaluated at signing time).  (1) PC1 / PC1f alone under E5 = 3;
# (2) is the same reachable with E5 = 1 when readyAt can fall on a boundary day (届长 {7, 9})?
cd 〈模型目录〉/v13; export TMO=1500
B="SunH=14 SunE=14 TMAX=84 V10=ALL SigKeep=TRUE"; XA='XSelf="any"'
TEXT=1 ./d1w.sh D13_4_e5_3_pc TypeOK,PC1,PC1f,InvWriteFresh,InvNoRegress "" $B "$XA" E5=3
TEXT=1 ./d1w.sh D13o_4_e5_1_e79_fb TypeOK,InvFbNotPastHead "" $B "$XA" E5=1 'ELEN={7, 9}' TMAX=70
TEXT=1 ./d1w.sh D13o_4_e5_2_fb TypeOK,InvFbNotPastHead "" $B "$XA" E5=2
