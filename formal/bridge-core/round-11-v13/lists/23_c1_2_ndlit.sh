#!/bin/bash
# C.1 #2, second reading of "the matured read is usable" in CRV-NODE-13 v13 (d): Mode "nd_lit" = the registry answers and its
# (possibly stale) matured head record satisfies the three record conditions - WITHOUT the premise that the witness chain is
# intact.  Only configurations in which the witness chain can break differ from list 20.
cd 〈模型目录〉/v13; export TMO=1500
M=CoreV13D1Auth; O=CoreV12D1Auth
T='NoDispPi=FALSE V13=ALL'; ML='Mode={"d2_final", "nd_lit"}'
PB='PB23 == t0 >= 0 => now <= t0 + 23 + (VK - vleft) * (3 + VLAT)
PB44 == t0 >= 0 => now <= t0 + 44'
MCADD="$PB" ./rg13.sh D12c_a13_text_nodisp_track D13l_2_a13_text_track $M $O $T "$ML" INV=TypeOK,TrackRec,TrackPid
MCADD="$PB" ./rg13.sh D12c_a13_text_nodisp_track D13l_2_a13_text_44 $M $O $T "$ML" INV=TypeOK,PB44
./rg13.sh D12c_a6_cell_text_nodisp D13l_2_a6_cell_text_track $M $O $T "$ML" INV=TypeOK,TrackRec,TrackPid
./rg13.sh D12c_a6_cell_mono_nodisp D13l_2_a6_cell_mono_track $M $O $T "$ML" INV=TypeOK,TrackRec,TrackPid
./rg13.sh D12c_4_hold_stay_23d_nodisp D13l_2_hold_stay_23d_track $M $O $T "$ML" INV=TypeOK,TrackRec,TrackHeld
# brake gap with a witness chain that may break (round 10: D12c_4a_gap_nodisp_witbreak), both readings
G4='SunH=14 SunE=14 TMAX=120 V10=ALL PiUrg=TRUE WitBreak=TRUE'
TEXT=1 ./d1w.sh D13o_2_gap_witbreak TypeOK,TrackBrakeGap13,TrackPid "" $G4
TEXT=1 ./d1w.sh D13l_2_gap_witbreak TypeOK,TrackBrakeGap13,TrackPid "" $G4 "$ML"
