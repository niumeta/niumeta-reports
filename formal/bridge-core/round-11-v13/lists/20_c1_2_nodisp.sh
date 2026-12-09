#!/bin/bash
# C.1 #2: N10-1 node rule as TEXT (CRV-NODE-13 v13 (d) / GBC-29 v15 (d'); note 25 v13; I-64 v13; I-75 v13).
# The round-10 candidate runs (NoDispPi = TRUE) replayed with the candidate constant OFF and the v13 text ON (V13 = ALL:
# "nodisp" = P-i pending /\ matured read usable in the sense of the text).  Negative controls: the v13 text without "nodisp".
cd 〈模型目录〉/v13; export TMO=1800
M=CoreV13D1Auth; O=CoreV12D1Auth
T='NoDispPi=FALSE V13=ALL'; NOD='V13={"fbfinal", "tsmono", "c14", "a51"}'
PB='PB23 == t0 >= 0 => now <= t0 + 23 + (VK - vleft) * (3 + VLAT)
PB44 == t0 >= 0 => now <= t0 + 44
PB43 == t0 >= 0 => now <= t0 + 43'
IG=TypeOK,InvBrakeGapBounded,InvBrakeGapHeld,InvBrakeGapTotal,InvHeldWitness12,InvNoResurrect,InvDeadClearSafe,InvPiNotDisplaced,TrackBrakeGap13,TrackPid
# ---- negative controls first: without (d) the round-10 violation and its measurement come back (36 d)
./rg13.sh D12_4a_gap D13n_2_gap_nodisp_off $M $O "$NOD"
./rg13.sh D12o_4a_gap_total_track D13n_2_gap_total_track_nodisp_off $M $O "$NOD" INV=TypeOK,TrackBrakeGap13,TrackPid
./rg13.sh D12_4a_gap D13n_2_pidis_nodisp_off $M $O "$NOD" INV=TypeOK,InvPiNotDisplaced
# ---- positive: the brake gap (18 d = 17 d + 1 granule), no veto, witness chain intact
./rg13.sh D12c_4a_gap_nodisp D13_2_gap $M $O $T INV=$IG
./rg13.sh D12c_4a_gap_nodisp_smallcap D13_2_gap_smallcap $M $O $T INV=$IG
# tighter by one day must fail (the bound is tight)
MCADD='PGap17 == bgap <= 17' ./rg13.sh D12c_4a_gap_nodisp D13n_2_gap_tight17 $M $O $T INV=TypeOK,PGap17
# ---- recovery (I-64 v13): witness chain intact 23 d; matured read failing while a P-i is pending: wide bound 44 d
MCADD="$PB" ./rg13.sh D12c_a6_cell_witok_nodisp D13_2_a6_cell_witok $M $O $T INV=TypeOK,InvRecoverReach,PB23,InvPiNotDisplaced,TrackRec
MCADD="$PB" ./rg13.sh D12c_a6_cell_witok_nodisp_held D13_2_a6_cell_witok_held $M $O $T
MCADD="$PB" ./rg13.sh D12c_a13_text_nodisp_track D13_2_a13_text_track $M $O $T INV=TypeOK,PB44,TrackRec,TrackPid
MCADD="$PB" ./rg13.sh D12c_a13_text_nodisp_track D13n_2_a13_text_43 $M $O $T INV=TypeOK,PB43
./rg13.sh D12c_a13_text_nodisp D13o_2_a13_text_25 $M $O $T
./rg13.sh D12c_a6_cell_text_nodisp D13o_2_a6_cell_text_25 $M $O $T
./rg13.sh D12c_a6_cell_mono_nodisp D13o_2_a6_cell_mono_25 $M $O $T
./rg13.sh D12c_4_hold_stay_23d_nodisp D13o_2_hold_stay_23d $M $O $T
./rg13.sh D12c_4_hold_forged_small_nodisp D13_2_hold_forged_small $M $O $T
# the same recovery configurations under the v13 text without (d): 23 d again (what (d) costs)
MCADD="$PB" ./rg13.sh D12c_a13_text_nodisp_track D13n_2_a13_text_track_nodisp_off $M $O NoDispPi=FALSE "$NOD" INV=TypeOK,InvRecoverReach,TrackRec
