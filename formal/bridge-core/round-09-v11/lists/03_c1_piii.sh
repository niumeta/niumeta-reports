#!/bin/bash
# C.1 #3 (P-iii writes the head record; D2 bound to the written record) and #4 (P-iii held; I-64 v11).  CoreV11D1Auth,
# V10 = ALL, V11 = ALL unless stated.  Serial.
cd "$(dirname "$0")/.."; export TMO=1800
MONO='Mono == w'"'"' >= w'
M1X='PM1 == minLeft >= 17
PD2 == ~xOther'
NOXHEAD='V11={"pgen", "pii2", "d2x", "hold", "apx"}'; NOD2X='V11={"pgen", "pii2", "xhead", "hold", "apx"}'; NOHOLD='V11={"pgen", "pii2", "xhead", "d2x", "apx"}'
B="SunH=14 SunE=14 TMAX=84 V10=ALL"
# ---- #3 negative (short): v10 "any record" / D2 bound to rec_p only / a D2 that signs any final 129 record in the fallback
MCEXTRA="$MONO
$M1X" CFGEXTRA='ACTION_CONSTRAINT Mono' ./d1y.sh D11n_3_noxhead_pick_oldest PM1 "" $B "$NOXHEAD"
MCEXTRA="$MONO
$M1X" CFGEXTRA='ACTION_CONSTRAINT Mono' ./d1y.sh D11n_3_nod2x_not_the_signed_record PD2 "" $B "$NOD2X"
./d1y.sh D11n_3_anysig_fallback TypeOK,PC1f "" $B V11=ALL 'Mode={"d2_anysig"}' D2Reuse=FALSE
# ---- #3 positive: Working stays at 129 (Mono)
I3=TypeOK,PM1h,PC1,PD2,InvRecoverReachVeto,InvWriteFresh,InvNoRegress,TrackRec,TrackLeftH
MCEXTRA="$MONO
$M1X" CFGEXTRA='ACTION_CONSTRAINT Mono' ./d1y.sh D11_3_xhead_mono $I3 "" $B V11=ALL
V="SunH=14 SunE=14 TMAX=98 WitBreak=TRUE V10=ALL V11=ALL"
for k in 1 2 3; do for l in 0 1; do
  MCEXTRA="$MONO
$M1X" CFGEXTRA='ACTION_CONSTRAINT Mono' ./d1y.sh D11_3_xhead_veto${k}_lat${l}_mono $I3 "" $V VK=$k VLAT=$l
done; done
# Working may fall back after the proposal: head 129 => one record (PC1); fallback branch with a honest D2 (PC1f):
# the text (proposal signature reusable inside its deadline) and without the reuse
MCEXTRA="$M1X" ./d1y.sh D11_3_xhead_fallback TypeOK,PC1,PD2,InvWriteFresh,InvNoRegress,InvRecoverReach,TrackRec "" $B V11=ALL T0Stay=TRUE
./d1y.sh D11x_3_fallback_pc1f_text    TypeOK,PC1f "" $B V11=ALL
./d1y.sh D11o_3_fallback_pc1f_noreuse TypeOK,PC1f,PC1 "" $B V11=ALL D2Reuse=FALSE
./d1y.sh D11o_3_fallback_noreuse_reach TypeOK,InvRecoverReach,InvRecoverReachHeld,TrackRec,TrackHeld "" $B V11=ALL D2Reuse=FALSE T0Stay=TRUE
# ---- #4 negative (short): v10 (no hold) = N8-2 in the form "a ripe proposal, Working back at 129, and 21 d again";
# "Working fell back => void"; "P-i may displace a held P-iii"
GW="SunH=14 SunE=14 TMAX=112 V10=ALL SmallCap=TRUE FN={10}"; G="SunH=14 SunE=14 TMAX=84 WitBreak=TRUE V10=ALL"
./d1y.sh D11n_4_nohold_witok  TypeOK,InvRecoverReachHeld "" $GW "$NOHOLD"
./d1y.sh D11n_4_nohold_lit    TypeOK,InvRecoverReachHeld "" $G "$NOHOLD"
./d1y.sh D11n_4_hold_void     TypeOK,InvRecoverReachHeld "" $G "$NOHOLD" 'Mode={"hold_void"}'
./d1y.sh D11n_4_pi_disp_held  TypeOK,InvRecoverReachHeld "" $G V11=ALL 'Mode={"pi_disp_held"}'
./d1y.sh D11n_4_nohold_i64lit TypeOK,InvRecoverReach "" $G "$NOHOLD"
# ---- #4 positive: the three configurations in which I-64 (original form) failed in round 8 + Working jitter {10, 129}
I4=TypeOK,InvRecoverReachHeld,InvHeldWitness,InvNoResurrect,InvDeadClearSafe,InvWriteFresh,InvNoRegress,TrackHeld
./d1y.sh D11_4_hold_forged_small_witok $I4 "" $GW V11=ALL
./d1y.sh D11_4_hold_forged_small       $I4 "" $G SmallCap=TRUE 'FN={10}' V11=ALL
./d1y.sh D11_4_hold_cell_text_lit      $I4 "" $G V11=ALL
./d1y.sh D11_4_hold_stay_23d TypeOK,InvRecoverReach,InvRecoverReachHeld,InvNoForgedBySmall,TrackRec,TrackHeld "" $G SmallCap=TRUE 'FN={10}' V11=ALL T0Stay=TRUE
# a voided veto on the fallback record: does the proposal survive when act[0] did NOT move past rec_p?
./d1y.sh D11o_4_hold_veto1 TypeOK,InvRecoverReachHeld,TrackHeld "" SunH=14 SunE=14 TMAX=98 V10=ALL V11=ALL VK=1 VLAT=0
# I-75: held witness with a captured 129 epoch that can write forged small records
./d1y.sh D11_4_heldwitness_cap129 TypeOK,InvHeldWitness,InvNoResurrect "" SunH=14 SunE=14 TMAX=84 Cap129=TRUE 'FN={10}' V10=ALL V11=ALL
echo "$(date +%H:%M:%S) NOTE lists/03_c1_piii.sh finished" >> results.log
