#!/bin/bash
# smoke of the round-11 switches / scenario constants (short horizons; not part of the results)
cd 〈模型目录〉/v13; export TMO=240
M=CoreV13D1Auth; O=CoreV12D1Auth
D2='Role="D2" NVals={24} FN={24} SunH=999 SunE=999 V10=ALLP OthCap=TRUE LagX=2 TsBack=1'
TEXT=1 ./d1w.sh S13_ts_on_exec_t42 TypeOK,InvNoFalseExec "" $D2 TMAX=42
TEXT=1 ./d1w.sh S13c_ts_on_rotmono_t42 TypeOK,InvNoFalseDev,InvNoFalseProp,InvNoFalseExec "" $D2 TMAX=42 'C13={"rotmono"}'
# (ii'): the fallback branch
FB='SunH=14 SunE=14 TMAX=84 V10=ALL'
TEXT=12 ./d1w.sh S13n_fb_off TypeOK,InvFbNotPastHead "" $FB 'Mode={"d2_final", "trk13"}'
TEXT=1 ./d1w.sh S13_fb_on TypeOK,InvFbNotPastHead,PC1,PC1f,InvRecoverReach,TrackRec "" $FB
# R12-L4: captured D2 proposes, never gives the execution co-signature
L4='SunH=14 SunE=14 TMAX=140 V10=ALL PiUrg=TRUE D2Cap=TRUE D2NoX=TRUE'
TEXT=12 ./d1w.sh S13n_l4_off TypeOK,TrackBrakeGap13,TrackPid "" $L4 'Mode={"d2_final", "trk13"}'
TEXT=1 ./d1w.sh S13_l4_on TypeOK,InvPiNotDisplaced,TrackBrakeGap13,TrackPid "" $L4
TEXT=1 ./d1w.sh S13_l4_on_adv TypeOK,InvPiNotDisplaced,TrackBrakeGap13,TrackPid "" $L4 'HeldSig="adv"'
TEXT=1 ./d1w.sh S13c_l4_on_adv_nd2 TypeOK,InvPiNotDisplaced,TrackBrakeGap13,TrackPid "" $L4 'HeldSig="adv"' 'C13={"nodisp2"}'
# D2-5 (a')
A='SunH=35 SunE=35 TMAX=70 V10=ALL RegOut=10 KeyDrop=TRUE'
TEXT=1 ./d1w.sh S13p_a51_on TypeOK,ProbeNoHonApxLate "" $A
TEXT=1 ./d1w.sh S13n_a51_off TypeOK,ProbeNoHonApxLate "" $A 'V13={"nodisp", "fbfinal", "tsmono", "c14"}'
