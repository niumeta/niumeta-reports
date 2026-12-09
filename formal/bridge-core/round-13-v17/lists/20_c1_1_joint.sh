#!/bin/bash
# C.1 #1 (v17): the joint run WITHOUT rotmono.  v17 text = V13 = ALL + V14 = {nodisp2, fbwait, tseff} + original (d) + the
# (d2) obligation (V17 piob).  Runs named V17 / D17 are under the v17 text; "u" = the same rule set with the round-12 scenario
# switch PiUrg in place of the obligation (TEXT=170 + PiUrg = appendix C.1 #1 as written).  Configurations of R12-4.1.
# Every run is compared with its round-12 counterpart (rotmono on, PiUrg): NOTE cmp lines.
. 〈模型目录〉/v17/defs17.sh; export TMO=2400
IG=InvBrakeGapTotal,InvPiNotDisplaced,InvFbNotPastHead,TrackBrakeGap13,TrackPid
IT=InvPiNotDisplaced,PPiOnTime,PGap48,InvFbNotPastHead,TrackBrakeGap13,TrackPid
# ---- constant 7-day epochs, full graph and VIEW (V2)
F D17_1_gap_e7 TypeOK,$IG,InvBrakeGapBounded,InvBrakeGapHeld,InvHeldWitness12,InvNoResurrect,InvDeadClearSafe $G4 TMAX=120
X VWJ V17_1_gap_e7 $IG $G4 TMAX=120
TEXT=170 F D17u_1_gap_e7 TypeOK,$IG $G4 $PU TMAX=120
F D17_1_l4_e7_t200 TypeOK,$IT $L4 TMAX=200
X VWJ V17_1_l4_e7_t200 $IT $L4 TMAX=200
TEXT=170 F D17u_1_l4_e7_t200 TypeOK,$IT $L4 $PU TMAX=200
F D17_1_gap_adv_e7 TypeOK,$IG $G4 TMAX=120 'HeldSig="adv"'
C D17_1_gap_e7=D16_1_gap_e7 V17_1_gap_e7=V16_1_gap_e7 D17u_1_gap_e7=D16_1_gap_e7 D17_1_l4_e7_t200=D16_1_l4_e7_t200 V17_1_l4_e7_t200=V16_1_l4_e7_t200 D17u_1_l4_e7_t200=D16_1_l4_e7_t200 D17_1_gap_adv_e7=D16_1_gap_adv_e7
# ---- {7, 9}: negative controls and positives
X VWJ V17n_1_gap_e79_no_nd2 InvBrakeGapTotal,TrackBrakeGap13 $G4 TMAX=105 "$E79" "$NO_ND2"
X VWJ V17o_1_gap_e79_no_nd2_track TrackBrakeGap13,TrackPid $G4 TMAX=105 "$E79" "$NO_ND2"
X VWJ V17_1_gap_e79 $IG $G4 TMAX=105 "$E79"
TEXT=170 X VWJ V17u_1_gap_e79 $IG $G4 $PU TMAX=105 "$E79"
X VWJ V17n_1_gap_e79_tight17 PGap17 $G4 TMAX=105 "$E79"
X VWJ V17_1_gap_e79_adv $IG $G4 TMAX=105 "$E79" 'HeldSig="adv"'
X VWJ V17_1_gap_e79_hon $IG $G4 TMAX=105 "$E79" 'HeldSig="hon"'
C V17n_1_gap_e79_no_nd2=V16n_1_gap_e79_no_nd2 V17o_1_gap_e79_no_nd2_track=V16o_1_gap_e79_no_nd2_track V17_1_gap_e79=V16_1_gap_e79 V17u_1_gap_e79=V16_1_gap_e79 V17n_1_gap_e79_tight17=V16n_1_gap_e79_tight17 V17_1_gap_e79_adv=V16_1_gap_e79_adv V17_1_gap_e79_hon=V16_1_gap_e79_hon
for x in 1 2 3; do F D17o_1_xlat${x}_e7 TypeOK,InvPiNotDisplaced,InvFbNotPastHead,TrackBrakeGap13,TrackPid $G4 TMAX=140 XLAT=$x; done
for x in 1 2 3; do X VWJ V17o_1_xlat${x}_e79 InvPiNotDisplaced,InvFbNotPastHead,TrackBrakeGap13,TrackPid $G4 TMAX=105 "$E79" XLAT=$x; done
C D17o_1_xlat1_e7=D16o_1_xlat1_e7 D17o_1_xlat2_e7=D16o_1_xlat2_e7 D17o_1_xlat3_e7=D16o_1_xlat3_e7 V17o_1_xlat1_e79=V16o_1_xlat1_e79 V17o_1_xlat2_e79=V16o_1_xlat2_e79 V17o_1_xlat3_e79=V16o_1_xlat3_e79
# ---- (ii') with fbwait: the fallback configurations, replays of TLA-10 runs under the v17 text
NS='TS="nonstrict"'; LT='CMP="lt"'; T='V13=ALL V14=T17 V17=ALL'
./rg17.sh D12_5_xhead_fallback D17_1_fb_ns $M $O12 $T "$NS" "$LT" INV=TypeOK,InvFbNotPastHead,PC1,PC1f,PD2,InvWriteFresh,InvNoRegress,PB24,TrackRec
./rg17.sh D12_5_stay_e79 D17_1_fb_stay_e79_ns $M $O12 $T "$NS" "$LT" INV=TypeOK,InvFbNotPastHead,InvNoForgedBySmall,InvWriteFresh,InvNoRegress,TrackRec
./rg17.sh D12_5a_latest_e5_1 D17_1_fb_sigkeep $M $O12 $T INV=TypeOK,PC1,PC1f,InvWriteFresh,InvNoRegress,InvFbNotPastHead
./rg17.sh D12_5a_latest_e5_1 D17_1_fb_sigkeep_e5_3 $M $O12 $T E5=3 INV=TypeOK,PC1,PC1f,InvWriteFresh,InvNoRegress
C D17_1_fb_ns=D16_1_fb_ns D17_1_fb_stay_e79_ns=D16_1_fb_stay_e79_ns D17_1_fb_sigkeep=D16_1_fb_sigkeep D17_1_fb_sigkeep_e5_3=D16_1_fb_sigkeep_e5_3
# registry silent from day 30 / 37 on: with fbwait the fallback execution is reachable (probe violated), without it it is not
FB='SunH=14 SunE=14 TMAX=77 V10=ALL T0Stay=TRUE'
for ro in 30 37; do
  PROPS=PNoExecOut F D17p_1_regout${ro} TypeOK $FB RegOut=$ro
  PROPS=PNoExecOut F D17n_1_regout${ro}_no_fbwait TypeOK $FB RegOut=$ro "$NO_FBW"
done
C D17p_1_regout30=D16p_1_regout30 D17n_1_regout30_no_fbwait=D16n_1_regout30_no_fbwait D17p_1_regout37=D16p_1_regout37 D17n_1_regout37_no_fbwait=D16n_1_regout37_no_fbwait
# ---- I-64 v17 table (witness chain intact): the seven round-9 configurations + three more under the v17 text
P=""
for r in D12_5_xhead_mono D12_5_xhead_veto1_lat0_mono D12_5_xhead_veto1_lat1_mono D12_5_xhead_veto2_lat0_mono D12_5_xhead_veto2_lat1_mono D12_5_xhead_veto3_lat0_mono D12_5_xhead_veto3_lat1_mono D12_5b_plat1 D12_4d_hold_stay_23d D12_5_stay_e7; do
  ./rg17.sh $r D17w_${r#D12_} $M $O12 $T WitBreak=FALSE; P="$P D17w_${r#D12_}=D16w_${r#D12_}"; done
C $P
