#!/bin/bash
# C.1 #4: piiiHeld v12 (R11-M2 + R11-L8; note 25 v12)
cd "$(dirname "$0")/.."; export TMO=1800
M=CoreV12D1Auth; O=CoreV11D1Auth; TX='V12=ALL D2Reuse=FALSE Mode={"d2_final"}'
G4="SunH=14 SunE=14 TMAX=120 V10=ALL PiUrg=TRUE"
IG=TypeOK,InvBrakeGapBounded,InvHeldWitness12,InvNoResurrect,InvDeadClearSafe,TrackBrakeGap
# ---- negative first: without the "chain not aged" conjunct (v11 form + authGen) the gap grows with the horizon
TEXT=1 ./d1z.sh D12n_4a_noage_gap TypeOK,InvBrakeGapBounded "" $G4 'Mode={"d2_final", "h12_noage"}'
TEXT=1 ./d1z.sh D12n_4a_v11hold_gap TypeOK,InvBrakeGapBounded "" $G4 'V12={"pgenrole"}'
TEXT=1 ./d1z.sh D12o_4a_noage_gap_t100 TypeOK,TrackBrakeGap "" $G4 'Mode={"d2_final", "h12_noage"}' TMAX=100
# ---- (b) R11-L8: without the authGen conjunct a forged small act[0] is "held"
L8="SunH=14 SunE=14 TMAX=84 Cap129=TRUE FN={10} V10=ALL"
TEXT=1 ./d1z.sh D12n_4b_noauth_heldwitness TypeOK,InvHeldWitness12 "" $L8 'Mode={"d2_final", "h12_noauth"}'
TEXT=1 ./d1z.sh D12n_4b_v11hold_heldwitness TypeOK,InvHeldWitness12 "" $L8 'V12={"pgenrole"}'
TEXT=1 ./d1z.sh D12_4b_heldwitness_cap129 TypeOK,InvHeldWitness12,InvHeldWitness,InvNoResurrect,InvDeadClearSafe "" $L8
# ---- (a) R11-M2 positive: held, the small epoch stops rotating, Working stays below 129 for long (horizon 120)
TEXT=1 ./d1z.sh D12_4a_gap $IG "" $G4
TEXT=1 ./d1z.sh D12_4a_gap_smallcap $IG "" $G4 SmallCap=TRUE 'FN={10}'
TEXT=1 ./d1z.sh D12_4a_gap_e79 $IG "" $G4 'ELEN={7, 9}' TMAX=105
# observations: the gap whatever sits in the cell (a P-iii that displaced a nearly ripe P-i); one voided veto at ripeness
# (the P-iii can no longer be written, is NOT held, and keeps the cell until readyAt + 30 d)
TEXT=1 ./d1z.sh D12o_4a_gap_total TypeOK,InvBrakeGapTotal "" $G4
TEXT=1 ./d1z.sh D12o_4a_gap_total_track TypeOK,TrackBrakeGap "" $G4
TEXT=1 ./d1z.sh D12o_4a_gap_veto1 TypeOK,InvBrakeGapBounded "" $G4 VK=1 VLAT=0
TEXT=1 ./d1z.sh D12o_4a_gap_veto1_track TypeOK,TrackBrakeGap "" $G4 VK=1 VLAT=0 TMAX=140
# ---- round-9 #4 configurations under the v12 text
I4=TypeOK,InvRecoverReachHeld,InvHeldWitness,InvHeldWitness12,InvBrakeGapBounded,InvNoResurrect,InvDeadClearSafe,InvWriteFresh,InvNoRegress,TrackHeld,TrackBrakeGap
for r in D11_4_hold_forged_small_witok D11_4_hold_forged_small D11_4_hold_cell_text_lit; do ./rg12.sh $r D12_4_${r#D11_4_} $M $O $TX INV=$I4; done
./rg12.sh D11_4_hold_stay_23d D12_4_hold_stay_23d $M $O $TX INV=TypeOK,InvRecoverReach,InvRecoverReachHeld,InvNoForgedBySmall,InvHeldWitness12,TrackRec,TrackHeld
./rg12.sh D11_4_hold_forged_small D12_4_hold_forged_small_ns $M $O $TX 'TS="nonstrict"' INV=$I4
# ---- round-9 negatives again under V12 = ALL
./rg12.sh D11n_4_pi_disp_held D12n_4_pi_disp_held $M $O V12=ALL
./rg12.sh D11n_4_nohold_witok D12n_4_nohold_witok $M $O V12=ALL
./rg12.sh D11n_4_nohold_lit   D12n_4_nohold_lit   $M $O V12=ALL
./rg12.sh D11n_4_hold_void    D12n_4_hold_void    $M $O V12=ALL
./rg12.sh D11n_4_nohold_i64lit D12n_4_nohold_i64lit $M $O V12=ALL
./rg12.sh D11o_4_hold_veto1 D12o_4_hold_veto1 $M $O $TX
# ---- (c) vetoTab capacity (note 13) with an action that never ends (a held P-iii): CoreV12VetoCap, vetoes only
VC() { n=$1; inv=$2; shift 2; declare -A K=([Slots]=6 [VoSlots]=5 [MaxProofLag]=26 [ReanchorAt]=47 [VIM]=26 [AgedIss]=47 [VCM]=1 [WithStops]=FALSE [WithVetoes]=TRUE
   [RecoverOn]=TRUE [RecLo]=2 [RecHi]=25 [RecNewer]=TRUE [DevOn]=TRUE [DevNewer]=FALSE [RotGuard]=TRUE [ReGuard]=FALSE [Split]=TRUE)
  for kv in "$@"; do K[${kv%%=*}]="${kv#*=}"; done; a=(); for k in "${!K[@]}"; do a+=("$k = ${K[$k]}"); done
  MCEXTRA='TrackCap == IF NValid > TLCGet(6) THEN TLCSet(6, NValid) /\ PrintT(<<"NEWCELLS", NValid>>) ELSE TRUE' ./gen12.sh CoreV12VetoCap "$n" "$inv" "" "${a[@]}"; }
VC C12_cap6_all InvCap,TrackCap
VC C12o_cap5_all InvCap,TrackCap Slots=5
VC C12n_cap4_all InvCap Slots=4
