#!/bin/bash
# C.1 #4, second follow-up of lists/04.  (1) The round-9 #4 replays carried InvBrakeGapBounded (needs PiUrg; violated by the
# displacement of a P-i anyway) and stopped there.  (2) InvRecoverReachHeld of round 9 has no premise on the age of the
# chain; under v12 the hold ends when the chain ages (D12_4_hold_stay_23d: the documented price, re-proposal + 21 d).
# The v12 form PHeld12 carries the premise "act[0] not aged".
cd "$(dirname "$0")/.."; export TMO=1200
M=CoreV12D1Auth; O=CoreV11D1Auth; TX='V12=ALL D2Reuse=FALSE Mode={"d2_final"}'
PH='PHeld12 == (hT >= 0 /\ ~Aged) => now <= hT + TP + 1 + (VK - vleft) * (3 + VLAT)'
I4c=TypeOK,PHeld12,InvHeldWitness,InvHeldWitness12,InvNoResurrect,InvDeadClearSafe,InvWriteFresh,InvNoRegress,TrackHeld
# negatives first (round-9 negatives, now against PHeld12)
for r in D11n_4_nohold_witok D11n_4_nohold_lit D11n_4_hold_void D11n_4_pi_disp_held; do MCADD="$PH" ./rg12.sh $r D12n_4c_${r#D11n_4_} $M $O V12=ALL INV=TypeOK,PHeld12; done
for r in D11_4_hold_forged_small_witok D11_4_hold_forged_small D11_4_hold_cell_text_lit; do MCADD="$PH" ./rg12.sh $r D12_4c_${r#D11_4_} $M $O $TX INV=$I4c; done
MCADD="$PH" ./rg12.sh D11_4_hold_forged_small D12_4c_hold_forged_small_ns $M $O $TX 'TS="nonstrict"' INV=$I4c
MCADD="$PH" ./rg12.sh D11_4_hold_stay_23d D12_4c_hold_stay_23d $M $O $TX INV=TypeOK,InvRecoverReach,PHeld12,InvNoForgedBySmall,InvHeldWitness12,TrackRec,TrackHeld
MCADD="$PH" ./rg12.sh D11o_4_hold_veto1 D12o_4c_hold_veto1 $M $O $TX INV=TypeOK,PHeld12,TrackHeld
# candidate NoDispPi: how late is the recovery when the matured read breaks after the decision; the gap with one voided veto
./rg12.sh D11a_13_text D12c_a13_text_nodisp_track $M $O $TX NoDispPi=TRUE INV=TypeOK,TrackRec
./rg12.sh D11a_6_cell_witok D12c_a6_cell_witok_nodisp_held $M $O $TX NoDispPi=TRUE INV=TypeOK,InvRecoverReach,InvDeadClearSafe,InvNoResurrect,InvWriteFresh,TrackRec
TMO=1800 TEXT=1 ./d1z.sh D12c_4a_gap_nodisp_veto1_track TypeOK,TrackBrakeGap "" SunH=14 SunE=14 TMAX=140 V10=ALL PiUrg=TRUE NoDispPi=TRUE VK=1 VLAT=0
