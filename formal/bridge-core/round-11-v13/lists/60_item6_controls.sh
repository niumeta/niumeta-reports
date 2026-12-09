#!/bin/bash
# Task item 6: CRV-NODE-14 v13, D2-5 v13 (a'), D2-16 (header time does not go back) - positive control + mutation each.
cd 〈模型目录〉/v13; export TMO=1200
M=CoreV13D1Auth; O=CoreV12D1Auth
# ---- D2-16 / I-80.  Target = the honest D2 chain (n = 24); the captured D1 produces the blocks and co-signs every P-ii the
# contract accepts; header time may go back by one day (TsBack 1, LagX 2).
D2='Role="D2" NVals={24} FN={24} SunH=999 SunE=999 V10=ALLP OthCap=TRUE LagX=2 TsBack=1'
NTS='V13={"nodisp", "fbfinal", "c14", "a51"}'
I3=TypeOK,InvNoFalseDev,InvNoFalseProp,InvNoFalseExec
TEXT=1 ./d1w.sh D13n_6_ts_off_dev TypeOK,InvNoFalseDev "" $D2 "$NTS" TMAX=49
TEXT=1 ./d1w.sh D13n_6_ts_off_exec TypeOK,InvNoFalseExec "" $D2 "$NTS" TMAX=49
TEXT=1 ./d1w.sh D13_6_ts_on_exec_t49 TypeOK,InvNoFalseExec "" $D2 TMAX=49
TEXT=1 ./d1w.sh D13_6_ts_on_exec_e79_t49 TypeOK,InvNoFalseExec "" $D2 TMAX=49 'ELEN={7, 9}'
TEXT=1 ./d1w.sh D13_6_ts_on_exec_t63 TypeOK,InvNoFalseExec "" $D2 TMAX=63
TEXT=1 ./d1w.sh D13x_6_ts_on_dev TypeOK,InvNoFalseDev "" $D2 TMAX=49
TEXT=1 ./d1w.sh D13x_6_ts_on_prop TypeOK,InvNoFalseProp "" $D2 TMAX=49
TEXT=1 ./d1w.sh D13c_6_ts_on_rotmono_t49 $I3 "" $D2 TMAX=49 'C13={"rotmono"}'
TEXT=1 ./d1w.sh D13c_6_ts_on_rotmono_e79_t49 $I3 "" $D2 TMAX=49 'ELEN={7, 9}' 'C13={"rotmono"}'
TEXT=1 ./d1w.sh D13c_6_ts_on_rotmono_t63 $I3 "" $D2 TMAX=63 'C13={"rotmono"}'
TEXT=1 ./d1w.sh D13c_6_rotmono_tsoff TypeOK,InvNoFalseDev "" $D2 "$NTS" TMAX=49 'C13={"rotmono"}'
# header time cannot go back at all (TsBack 0) = the monotone-envelope candidate = TLA-10 D12_1c_d2tgt_lag2 at a shorter horizon
TEXT=1 ./d1w.sh D13_6_ts_back0_lag2 $I3 "" $D2 TsBack=0 TMAX=56 'ELEN={7, 9}'
# target = the honest D1 chain (129 epoch after the window; pure-signature rotation), captured D2 co-signs; a block whose
# header time goes back is committed although D1 is honest (followers in cold recovery skip the check)
D1T='SunH=7 SunE=7 V10=ALLP OthCap=TRUE D2Cap=TRUE LagX=2 TsBack=1'
TEXT=1 ./d1w.sh D13x_6_d1tgt_ts_on_dev TypeOK,InvNoFalseDev "" $D1T TMAX=49
TEXT=1 ./d1w.sh D13_6_d1tgt_ts_on_exec TypeOK,InvNoFalseExec "" $D1T TMAX=49
TEXT=1 ./d1w.sh D13c_6_d1tgt_rotmono $I3 "" $D1T TMAX=49 'C13={"rotmono"}'
# ---- CRV-NODE-14 v13 (submitter): honest signatures are given, a HONEST submitter submits them later (HeldSig hon).  The
# D2 is honest but never manages the execution co-signature (D2NoX), so that P-iii proposals run into their expiry and a P-i
# gets proposed; {7, 9} because a fresh final 129 record must exist on that very day (51 = 6 x 7 + 9).
G4='SunH=14 SunE=14 V10=ALL PiUrg=TRUE D2NoX=TRUE'
NC14='V13={"nodisp", "fbfinal", "tsmono", "a51"}'
IT=TypeOK,InvPiNotDisplaced,TrackBrakeGap13,TrackPid
TEXT=1 ./d1w.sh D13n_6_c14_off TypeOK,InvPiNotDisplaced "" $G4 "$NC14" TMAX=126 'ELEN={7, 9}' 'HeldSig="hon"'
TEXT=1 ./d1w.sh D13n_6_c14_off_track TypeOK,TrackBrakeGap13,TrackPid "" $G4 "$NC14" TMAX=126 'ELEN={7, 9}' 'HeldSig="hon"'
TEXT=1 ./d1w.sh D13_6_c14_on $IT "" $G4 TMAX=126 'ELEN={7, 9}' 'HeldSig="hon"'
TEXT=1 ./d1w.sh D13_6_c14_on_e7 $IT "" $G4 TMAX=140 'HeldSig="hon"'
TEXT=1 ./d1w.sh D13_6_c14_on_witbreak TypeOK,InvPiNotDisplaced,TrackPid "" $G4 TMAX=126 'ELEN={7, 9}' 'HeldSig="hon"' WitBreak=TRUE
# the same with an honest D2 that does execute (no captured domain, nothing slow): G4 of TLA-10, shorter horizon
TEXT=1 ./d1w.sh D13_6_c14_on_g4 $IT,InvBrakeGapTotal "" SunH=14 SunE=14 V10=ALL PiUrg=TRUE TMAX=84 'ELEN={7, 9}' 'HeldSig="hon"'
# ---- D2-5 v13 (a'): the approve key of a honest in-window small epoch between epoch age 26 d and 51 d (registry silent from day 10)
A='SunH=35 SunE=35 TMAX=70 V10=ALL RegOut=10 KeyDrop=TRUE'
NA51='V13={"nodisp", "fbfinal", "tsmono", "c14"}'
TEXT=1 ./d1w.sh D13p_6_a51_on TypeOK,ProbeNoHonApxLate "" $A
TEXT=1 ./d1w.sh D13n_6_a51_off TypeOK,ProbeNoHonApxLate "" $A "$NA51"
TEXT=1 ./d1w.sh D13_6_a51_on_safe TypeOK,InvGradHardAuth,InvNoForgedBySmall,InvOutageWindow,InvAuthBound,TrackOvh "" $A
./rg13.sh D12b_6_regout_window D13_6_a51_regout_window $M $O V13=ALL KeyDrop=TRUE
./rg13.sh D12b_6_ovh_cap D13_6_a51_ovh_cap $M $O V13=ALL KeyDrop=TRUE
./rg13.sh D12b_6_ovh_cap D13o_6_a51_off_ovh_cap $M $O "$NA51" KeyDrop=TRUE
