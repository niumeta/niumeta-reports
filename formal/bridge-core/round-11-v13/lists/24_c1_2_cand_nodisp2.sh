#!/bin/bash
# N11-1 (R12-L4 is not closed by (d): at the expiry of its P-iii the captured D2 proposes the next one before a P-i gets in,
# with the self-proof the honest 129 members signed while the cell held the expiring P-iii).  CANDIDATE "nodisp2" (NOT the
# text): no proposal signature while the chain is aged - or will be aged before the record leaves the proposal age window -
# and the matured read is usable, whatever is in the cell.  (1) the R12-L4 scenario under the candidate; (2) what the
# candidate costs the honest cases (brake gap, recovery bounds).
cd 〈模型目录〉/v13; export TMO=1800
M=CoreV13D1Auth; O=CoreV12D1Auth
L4='SunH=14 SunE=14 V10=ALL PiUrg=TRUE D2Cap=TRUE D2NoX=TRUE'; G4='SunH=14 SunE=14 V10=ALL PiUrg=TRUE'
ND2='C13={"nodisp2"}'; T='NoDispPi=FALSE V13=ALL'
PP='PPiOnTime == (slot.kind = "aged" /\ wit) => now <= slot.ready
PGap48 == bgap <= 48
PGap47 == bgap <= 47'
PB='PB23 == t0 >= 0 => now <= t0 + 23 + (VK - vleft) * (3 + VLAT)
PB24 == t0 >= 0 => now <= t0 + 24 + (VK - vleft) * (3 + VLAT)
PB25 == t0 >= 0 => now <= t0 + 25
PB44 == t0 >= 0 => now <= t0 + 44'
IT=TypeOK,InvPiNotDisplaced,PPiOnTime,PGap48,TrackBrakeGap13,TrackPid
# ---- (1) R12-L4 under the candidate
MCEXTRA="$PP" TEXT=1 ./d1w.sh D13c_2_l4_nd2_e79 $IT "" $L4 TMAX=126 'ELEN={7, 9}' "$ND2"
MCEXTRA="$PP" TEXT=1 ./d1w.sh D13c_2_l4_nd2_adv_e79 $IT "" $L4 TMAX=126 'ELEN={7, 9}' 'HeldSig="adv"' "$ND2"
MCEXTRA="$PP" TEXT=1 ./d1w.sh D13c_2_l4_nd2_t200 $IT "" $L4 TMAX=200 "$ND2"
MCEXTRA="$PP" TEXT=1 ./d1w.sh D13cn_2_l4_nd2_tight47 TypeOK,PGap47 "" $L4 TMAX=126 'ELEN={7, 9}' "$ND2"
MCEXTRA="$PP" TEXT=1 ./d1w.sh D13c_2_nox_nd2_adv_e79 $IT "" $G4 D2NoX=TRUE TMAX=126 'ELEN={7, 9}' 'HeldSig="adv"' "$ND2"
MCEXTRA="$PP" TEXT=1 ./d1w.sh D13c_2_l4_nd2_witbreak TypeOK,InvPiNotDisplaced,TrackBrakeGap13,TrackPid "" $L4 TMAX=126 'ELEN={7, 9}' WitBreak=TRUE "$ND2"
# the candidate WITHOUT the text rule (d): is "nodisp2" alone enough?
MCEXTRA="$PP" TEXT=1 ./d1w.sh D13c_2_l4_nd2only_e79 $IT "" $L4 TMAX=126 'ELEN={7, 9}' "$ND2" 'V13={"fbfinal", "tsmono", "c14", "a51"}'
# ---- (2) honest cases under the candidate: brake gap (18 d), recovery (23 d / 44 d), fallback, P-ii then P-iii
IG=TypeOK,InvBrakeGapBounded,InvBrakeGapHeld,InvBrakeGapTotal,InvHeldWitness12,InvNoResurrect,InvDeadClearSafe,InvPiNotDisplaced,TrackBrakeGap13,TrackPid
./rg13.sh D12c_4a_gap_nodisp D13c_2_gap_nd2 $M $O $T "$ND2" INV=$IG
MCADD="$PB" ./rg13.sh D12c_a6_cell_witok_nodisp D13c_2_a6_cell_witok_nd2 $M $O $T "$ND2" PiUrg=TRUE INV=TypeOK,PB24,InvPiNotDisplaced,TrackRec
MCADD="$PB" ./rg13.sh D12c_a6_cell_witok_nodisp D13co_2_a6_cell_witok_nd2_pb23 $M $O $T "$ND2" PiUrg=TRUE INV=TypeOK,PB23
MCADD="$PB" ./rg13.sh D12c_a13_text_nodisp_track D13c_2_a13_text_nd2_track $M $O $T "$ND2" PiUrg=TRUE INV=TypeOK,TrackRec,TrackPid
# (the replayed MC modules of these three already define PB23 / PB24: only new names are added)
PX='PX25 == t0 >= 0 => now <= t0 + 25'
MCADD="$PX" ./rg13.sh D12_5_xhead_mono D13c_2_xhead_mono_nd2 $M $O V13=ALL "$ND2" PiUrg=TRUE INV=TypeOK,PM1h,PC1,PD2,PB24,InvWriteFresh,InvNoRegress,TrackRec
MCADD="$PX" ./rg13.sh D12_5_xhead_mono D13co_2_xhead_mono_nd2_pb23 $M $O V13=ALL "$ND2" PiUrg=TRUE INV=TypeOK,PB23
MCADD="$PX" ./rg13.sh D12_5_xhead_fallback D13c_2_xhead_fallback_nd2 $M $O V13=ALL "$ND2" PiUrg=TRUE INV=TypeOK,PC1,PC1f,PD2,InvWriteFresh,InvNoRegress,PX25,TrackRec
MCADD="$PX" ./rg13.sh D12_5_stay_e79 D13c_2_stay_e79_nd2 $M $O V13=ALL "$ND2" PiUrg=TRUE INV=TypeOK,PX25,InvNoForgedBySmall,InvWriteFresh,InvNoRegress,TrackRec
# the same replays with PiUrg only (no candidate), as the reference for the lines above
MCADD="$PX" ./rg13.sh D12_5_xhead_mono D13o_2_xhead_mono_piurg $M $O V13=ALL PiUrg=TRUE INV=TypeOK,PB23,TrackRec
MCADD="$PB" ./rg13.sh D12c_a6_cell_witok_nodisp D13o_2_a6_cell_witok_piurg $M $O $T PiUrg=TRUE INV=TypeOK,PB23,TrackRec
# I-64 second half under the v13 text with the premise "chain not aged" (list 20 replayed the round-9 form)
./rg13.sh D12_4d_hold_forged_small D13_2_hold_forged_small_held12 $M $O V13=ALL
./rg13.sh D12_4d_hold_stay_23d D13_2_hold_stay_23d_held12 $M $O V13=ALL
# ---- (3) no captured domain at all (honest D2 that executes; G4 of TLA-10), signatures submitted late by anybody, {7, 9}:
# the v13 text (D13_2_gap_adv_e79 of list 22: InvPiNotDisplaced violated) - what happens to the 18-day gap; then the candidate
MCEXTRA="$PP" TEXT=1 ./d1w.sh D13x_2_gap_adv_e79_total TypeOK,InvBrakeGapTotal,TrackBrakeGap13 "" $G4 TMAX=105 'ELEN={7, 9}' 'HeldSig="adv"'
MCEXTRA="$PP" TEXT=1 ./d1w.sh D13c_2_gap_adv_e79_nd2 TypeOK,InvPiNotDisplaced,InvBrakeGapTotal,TrackBrakeGap13,TrackPid "" $G4 TMAX=105 'ELEN={7, 9}' 'HeldSig="adv"' "$ND2"
