#!/bin/bash
# C.1 #2, the large runs: {7, 9}; the round-9 "P-ii then P-iii" configuration; one voided veto (the branch (d) does not cover)
cd 〈模型目录〉/v13; export TMO=2400
M=CoreV13D1Auth; O=CoreV12D1Auth; T='NoDispPi=FALSE V13=ALL'
IG=TypeOK,InvBrakeGapBounded,InvBrakeGapHeld,InvBrakeGapTotal,InvHeldWitness12,InvNoResurrect,InvDeadClearSafe,InvPiNotDisplaced,TrackBrakeGap13,TrackPid
./rg13.sh D12c_4a_gap_nodisp_veto1_track D13_2_gap_veto1_track $M $O $T INV=TypeOK,InvBrakeGapHeld,InvPiNotDisplaced,TrackBrakeGap13,TrackPid
./rg13.sh D12c_4a_gap_nodisp_e79 D13_2_gap_e79 $M $O $T INV=$IG
./rg13.sh D12c_8_pii_then_piii_gap D13_2_pii_then_piii_gap $M $O $T INV=TypeOK,InvBrakeGapBounded,InvBrakeGapHeld,InvDevReach,InvHeldWitness12,InvPiNotDisplaced,TrackBrakeGap13
