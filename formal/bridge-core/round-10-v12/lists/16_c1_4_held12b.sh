#!/bin/bash
# C.1 #4, third follow-up: InvRecoverReachHeld12 (ghost agedR: premise "the chain has not aged since the proposal became
# ripe") instead of PHeld12 of lists/15, whose premise "not aged now" is reset by a P-i execution (D12_4c_..._witok).
cd "$(dirname "$0")/.."; export TMO=1200
M=CoreV12D1Auth; O=CoreV11D1Auth; TX='V12=ALL D2Reuse=FALSE Mode={"d2_final"}'
I4d=TypeOK,InvRecoverReachHeld12,InvHeldWitness,InvHeldWitness12,InvNoResurrect,InvDeadClearSafe,InvWriteFresh,InvNoRegress,TrackHeld
for r in D11n_4_nohold_witok D11n_4_nohold_lit D11n_4_hold_void; do ./rg12.sh $r D12n_4d_${r#D11n_4_} $M $O V12=ALL INV=TypeOK,InvRecoverReachHeld12; done
for r in D11_4_hold_forged_small_witok D11_4_hold_forged_small D11_4_hold_cell_text_lit; do ./rg12.sh $r D12_4d_${r#D11_4_} $M $O $TX INV=$I4d; done
./rg12.sh D11_4_hold_forged_small D12_4d_hold_forged_small_ns $M $O $TX 'TS="nonstrict"' INV=$I4d
./rg12.sh D11_4_hold_stay_23d D12_4d_hold_stay_23d $M $O $TX INV=TypeOK,InvRecoverReach,InvRecoverReachHeld12,InvNoForgedBySmall,InvHeldWitness12,TrackRec,TrackHeld
./rg12.sh D11o_4_hold_veto1 D12o_4d_hold_veto1 $M $O $TX INV=TypeOK,InvRecoverReachHeld12,TrackHeld
TEXT=1 ./d1z.sh D12_4d_gap_held12 TypeOK,InvRecoverReachHeld12,InvHeldWitness12,TrackHeld "" SunH=14 SunE=14 TMAX=120 V10=ALL PiUrg=TRUE
