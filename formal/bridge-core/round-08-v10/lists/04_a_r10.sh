#!/bin/bash
# C.1 A #4 (order test, P-ii, captured 129 epoch, variable real epoch length), #10 (execution-time record + voided vetoes),
# #11 (D2 window), and the configurations of joint review v10 section 6 (R10-H1 (a) (b), R10-M1, R10-M4) ON THE v10 TEXT
# (no candidate repair in the model).  CoreV10D1Auth.  Serial.
cd "$(dirname "$0")/.."; export TMO=900
MONO='Mono == w'"'"' >= w'
C="SunH=14 SunE=14 TMAX=84 Cap129=TRUE"; FN1='FN={129}'
NODEADP='V10={"sp", "ord", "disp", "xsel", "d2w", "pii"}'
V9ORDP='V10={"sp", "disp", "xsel", "d2w", "pii"}'
# ---- #4 positive: without the dead-proposal rule and with 7-day real epochs the v10 order test lets P-ii through
./d1x.sh D10_4_dev_e7_nodeadrule TypeOK,InvDevReach,InvReanchorNotBlockedByK,InvNoRegress "" $C "$FN1" "$NODEADP"
# #4 positive for P-i / P-iii: a captured 129 epoch writes forged SMALL records (any snapshot) - recovery from the next record
./d1x.sh D10_4_cap129_small_stay TypeOK,InvReanchorNotBlockedByK,InvNoRegress,InvWriteFresh,TrackRec "" $C 'FN={10}' V10=ALL T0Stay=TRUE
# #4 negative: the v9 order test k* >= act[0].k, real epochs of 7 or 9 days: the forged number runs ahead (phase window closes)
./d1x.sh D10n_4_v9order_e79 TypeOK,InvReanchorNotBlockedByK "" $C "$FN1" "$V9ORDP" 'ELEN={7, 9}'
# ---- R10-H1 (a): a captured 129 epoch rotates once while P-ii is pending; cancelChainOp clears the LIVE P-ii
./d1x.sh D10x_R10H1a_cancel_live_pii TypeOK,InvDevReach "" $C "$FN1" V10=ALLP
./d1x.sh D10x_R10H1a_deadsafe        TypeOK,InvDeadClearSafe "" $C "$FN1" V10=ALLP
./d1x.sh D10x_R10H1a_xhash           TypeOK,InvDevReach "" $C "$FN1" 'V10={"sp", "ord", "disp", "dead", "xsel", "d2w", "pii", "pii_xhash"}'
# ---- R10-H1 (b): the forged number leads the matured head (real epochs of 9 days): P-ii cannot be proposed (no dead rule here)
./d1x.sh D10x_R10H1b_k_leads_e9  TypeOK,InvDevReach "" $C "$FN1" "$NODEADP" 'ELEN={9}'
./d1x.sh D10x_R10H1b_k_leads_e79 TypeOK,InvDevReach "" $C "$FN1" "$NODEADP" 'ELEN={7, 9}'
# ---- #10 execution-time record under voided vetoes (another shard's D1 chain), Working stays at 129 (Mono)
V="SunH=14 SunE=14 TMAX=98 WitBreak=TRUE V10=ALL"
I10=TypeOK,InvRecoverReachVeto,InvWriteFresh,InvNoRegress,TrackRec
for k in 1 2 3; do for l in 0 1; do
  MCEXTRA="$MONO" CFGEXTRA='ACTION_CONSTRAINT Mono' ./d1x.sh D10_10_veto${k}_lat${l}_mono $I10 "" $V VK=$k VLAT=$l
done; done
# Working may fall back after the proposal (premise T0Stay: the bound is claimed only while Working stays at 129)
./d1x.sh D10_10_veto2_lat1_fallback $I10 "" $V VK=2 VLAT=1 T0Stay=TRUE
# negative: the fixed proposal record (v9; with the N7-4 check): ONE voided veto and the 25 d age limit is missed
XNEW='V10={"sp", "ord", "disp", "dead", "d2w", "xnew"}'
MCEXTRA="$MONO" CFGEXTRA='ACTION_CONSTRAINT Mono' ./d1x.sh D10n_10_fixedrec_veto1 TypeOK,InvRecoverReachVeto "" SunH=14 SunE=14 TMAX=98 WitBreak=TRUE "$XNEW" VK=1 VLAT=0
MCEXTRA="$MONO" CFGEXTRA='ACTION_CONSTRAINT Mono' ./d1x.sh D10r_10_fixedrec_veto0 TypeOK,InvRecoverReachVeto "" SunH=14 SunE=14 TMAX=98 WitBreak=TRUE "$XNEW" VK=0
# ---- R10-M1: whoever executes picks ANY candidate; remaining epoch age of the written record
M1X='PM1 == minLeft >= 17
PC4 == ~(ExecRecPre /\ \E a, b, c, d \in {r \in XCands : XOK(r)} : a.snap < b.snap /\ b.snap < c.snap /\ c.snap < d.snap)
PD2 == ~xOther'
MCEXTRA="$MONO
$M1X" CFGEXTRA='ACTION_CONSTRAINT Mono' ./d1x.sh D10x_R10M1_pick_oldest PM1 "" SunH=14 SunE=14 TMAX=84 V10=ALL
MCEXTRA="$MONO
$M1X" CFGEXTRA='ACTION_CONSTRAINT Mono' ./d1x.sh D10x_R10M1_left_measure TypeOK,TrackLeft "" SunH=14 SunE=14 TMAX=84 V10=ALL VK=1 VLAT=1
MCEXTRA="$MONO
$M1X" CFGEXTRA='ACTION_CONSTRAINT Mono' ./d1x.sh D10x_R10M1_four_candidates PC4 "" SunH=14 SunE=14 TMAX=84 V10=ALL 'XSelf="any"'
MCEXTRA="$MONO
$M1X" CFGEXTRA='ACTION_CONSTRAINT Mono' ./d1x.sh D10x_R10M1_not_the_approved_record PD2 "" SunH=14 SunE=14 TMAX=84 V10=ALL
# ---- #11 D2 window (R9-M4): a captured small Working finalises a forged 129 roster, the (captured / foundation) D2 co-signs
F="SunH=14 SunE=14 TMAX=70 SmallCap=TRUE FN={10} WitBreak=TRUE"
./d1x.sh D10_11_d2open_nofoundation TypeOK,InvRecoverNoFoundation,InvRecoverTwoDomain "" $F V10=ALL D2Closed=FALSE D2Cap=TRUE 'RForge="d2cap"'
./d1x.sh D10_11_d2closed_twodomain TypeOK,InvRecoverNoFoundation,InvRecoverTwoDomain "" $F V10=ALL RegBug=TRUE
./d1x.sh D10_11_d2closed_d2cap     TypeOK,InvRecoverNoFoundation,InvRecoverTwoDomain "" $F V10=ALL D2Cap=TRUE 'RForge="d2cap"'
NOD2W='V10={"sp", "ord", "disp", "dead", "xsel"}'
./d1x.sh D10n_11_nod2w_foundation TypeOK,InvRecoverNoFoundation "" $F "$NOD2W" D2Closed=FALSE D2Cap=TRUE 'RForge="d2cap"'
MCEXTRA='PF == ~recForged' ./d1x.sh D10n_11_nod2w_forged_roster PF "" $F "$NOD2W" D2Closed=FALSE D2Cap=TRUE 'RForge="d2cap"'
# ---- R10-M4: the same forged roster through rotate-with-matured-proof (path i) / P-i, witness chain intact
F2="SunH=14 SunE=14 TMAX=70 SmallCap=TRUE FN={10}"
MCEXTRA='PCF == act0.f # 2' ./d1x.sh D10x_R10M4_rotate_d2open PCF "" $F2 V10=ALL D2Closed=FALSE D2Cap=TRUE 'RForge="d2cap"'
./d1x.sh D10x_R10M4_honest_d2_rotate TypeOK,InvForgedNeedsD2 "" $F2 V10=ALL 'RForge="any"'
./d1x.sh D10x_R10M4_honest_d2_hardcap TypeOK,InvAuthHardCap "" $F2 V10=ALL 'RForge="any"'
MCEXTRA='PX == ~recForged' ./d1x.sh D10x_R10M4_honest_d2_piii PX "" $F2 WitBreak=TRUE V10=ALL 'RForge="any"'
echo "$(date +%H:%M:%S) NOTE lists/04_a_r10.sh finished" >> results.log
