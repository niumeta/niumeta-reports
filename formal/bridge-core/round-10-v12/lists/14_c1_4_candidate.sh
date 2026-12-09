#!/bin/bash
# C.1 #4, follow-up of D12_4a_gap (InvBrakeGapBounded violated under the v12 text: a P-iii proposal displaces a P-i that
# is about to execute).  CANDIDATE node rule NoDispPi (NOT the text): honest co-signers do not displace an un-expired P-i
# while the matured read of the registry works.  Brake gap and recovery bounds under the candidate.
cd "$(dirname "$0")/.."; export TMO=1800
M=CoreV12D1Auth; O=CoreV11D1Auth; TX='V12=ALL D2Reuse=FALSE Mode={"d2_final"}'
G4="SunH=14 SunE=14 TMAX=120 V10=ALL PiUrg=TRUE NoDispPi=TRUE"
IG=TypeOK,InvBrakeGapBounded,InvBrakeGapTotal,InvHeldWitness12,InvNoResurrect,InvDeadClearSafe,TrackBrakeGap
TEXT=1 ./d1z.sh D12c_4a_gap_nodisp $IG "" $G4
TEXT=1 ./d1z.sh D12c_4a_gap_nodisp_smallcap $IG "" $G4 SmallCap=TRUE 'FN={10}'
TEXT=1 ./d1z.sh D12c_4a_gap_nodisp_e79 $IG "" $G4 'ELEN={7, 9}' TMAX=105
TEXT=1 ./d1z.sh D12c_4a_gap_nodisp_witbreak TypeOK,InvBrakeGapBounded,TrackBrakeGap "" $G4 WitBreak=TRUE
TEXT=1 ./d1z.sh D12c_4a_gap_nodisp_veto1 TypeOK,InvBrakeGapBounded,TrackBrakeGap "" $G4 VK=1 VLAT=0 TMAX=140
# recovery (I-64) under the candidate: the round-9 configurations with a pending P-i
./rg12.sh D11_4_hold_stay_23d D12c_4_hold_stay_23d_nodisp $M $O $TX NoDispPi=TRUE INV=TypeOK,InvRecoverReach,InvRecoverReachHeld,InvNoForgedBySmall,TrackRec,TrackHeld
./rg12.sh D11a_6_cell_text D12c_a6_cell_text_nodisp $M $O $TX NoDispPi=TRUE
./rg12.sh D11a_6_cell_mono D12c_a6_cell_mono_nodisp $M $O $TX NoDispPi=TRUE
./rg12.sh D11a_6_cell_witok D12c_a6_cell_witok_nodisp $M $O $TX NoDispPi=TRUE
./rg12.sh D11a_13_text D12c_a13_text_nodisp $M $O $TX NoDispPi=TRUE
./rg12.sh D11_4_hold_forged_small D12c_4_hold_forged_small_nodisp $M $O $TX NoDispPi=TRUE INV=TypeOK,InvRecoverReachHeld,InvHeldWitness12,InvNoResurrect,InvDeadClearSafe,TrackHeld
