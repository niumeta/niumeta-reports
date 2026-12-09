#!/bin/bash
# C.1 #1: the v14 node rules TOGETHER (V13 = ALL + V14 = ALL = the v16 text): nodisp2 + (d) + (ii') with fbwait + rotmono (v16
# start point) + monotone envelope.  G4 (no captured domain) / L4 (captured D2 that never gives the execution co-signature),
# epoch lengths {7, 9}, horizon 105 - 126, HeldSig none / hon / adv, XLAT 0..3.  (TsBack = 1 and the InvNoFalse* part: lists
# 50 / 52.)  Negative controls: the text without one V14 switch.
. 〈模型目录〉/v16/defs16.sh; export TMO=2400
IG=InvBrakeGapTotal,InvPiNotDisplaced,InvFbNotPastHead,TrackBrakeGap13,TrackPid
IT=InvPiNotDisplaced,PPiOnTime,PGap48,InvFbNotPastHead,TrackBrakeGap13,TrackPid
# ---- constant 7-day epochs, full graph (and the same under the VIEW: V2 of the VIEW validation)
F D16_1_gap_e7 TypeOK,$IG,InvBrakeGapBounded,InvBrakeGapHeld,InvHeldWitness12,InvNoResurrect,InvDeadClearSafe $G4 TMAX=120
X VWJ V16_1_gap_e7 $IG $G4 TMAX=120
F D16_1_l4_e7_t200 TypeOK,$IT $L4 TMAX=200
X VWJ V16_1_l4_e7_t200 $IT $L4 TMAX=200
F D16_1_gap_adv_e7 TypeOK,$IG $G4 TMAX=120 'HeldSig="adv"'
# ---- negative controls under the VIEW (V3) and the positives they belong to: epoch lengths {7, 9}
X VWJ V16n_1_gap_e79_no_nd2 InvBrakeGapTotal,TrackBrakeGap13 $G4 TMAX=105 "$E79" "$NO_ND2"
X VWJ V16o_1_gap_e79_no_nd2_track TrackBrakeGap13,TrackPid $G4 TMAX=105 "$E79" "$NO_ND2"
X VWJ V16_1_gap_e79 $IG $G4 TMAX=105 "$E79"
X VWJ V16n_1_gap_e79_tight17 PGap17 $G4 TMAX=105 "$E79"
X VWJ V16_1_gap_e79_adv $IG $G4 TMAX=105 "$E79" 'HeldSig="adv"'
X VWJ V16_1_gap_e79_hon $IG $G4 TMAX=105 "$E79" 'HeldSig="hon"'
for x in 1 2 3; do X VWJ V16o_1_xlat${x}_e79 InvPiNotDisplaced,InvFbNotPastHead,TrackBrakeGap13,TrackPid $G4 TMAX=105 "$E79" XLAT=$x; done
for x in 1 2 3; do F D16o_1_xlat${x}_e7 TypeOK,InvPiNotDisplaced,InvFbNotPastHead,TrackBrakeGap13,TrackPid $G4 TMAX=140 XLAT=$x; done
# ---- (ii') with fbwait: the fallback configurations (non-strict header time), replays of TLA-10 runs under the v16 text
NS='TS="nonstrict"'; LT='CMP="lt"'
./rg16.sh D12_5_xhead_fallback D16_1_fb_ns $M $O12 V13=ALL V14=ALL "$NS" "$LT" PiUrg=TRUE INV=TypeOK,InvFbNotPastHead,PC1,PC1f,PD2,InvWriteFresh,InvNoRegress,PB24,TrackRec
./rg16.sh D12_5_stay_e79 D16_1_fb_stay_e79_ns $M $O12 V13=ALL V14=ALL "$NS" "$LT" PiUrg=TRUE INV=TypeOK,InvFbNotPastHead,InvNoForgedBySmall,InvWriteFresh,InvNoRegress,TrackRec
./rg16.sh D12_5a_latest_e5_1 D16_1_fb_sigkeep $M $O12 V13=ALL V14=ALL PiUrg=TRUE INV=TypeOK,PC1,PC1f,InvWriteFresh,InvNoRegress,InvFbNotPastHead
./rg16.sh D12_5a_latest_e5_1 D16_1_fb_sigkeep_e5_3 $M $O12 V13=ALL V14=ALL PiUrg=TRUE E5=3 INV=TypeOK,PC1,PC1f,InvWriteFresh,InvNoRegress
# registry silent from day 30 / 37 on: with fbwait the fallback execution is reachable (probe violated), without it it is not
FB='SunH=14 SunE=14 TMAX=77 V10=ALL T0Stay=TRUE'
for ro in 30 37; do
  PROPS=PNoExecOut F D16p_1_regout${ro} TypeOK $FB RegOut=$ro
  PROPS=PNoExecOut F D16n_1_regout${ro}_no_fbwait TypeOK $FB RegOut=$ro "$NO_FBW"
done
# ---- I-64 v14 table (witness chain intact): the seven round-9 configurations + three more under the v16 text
for r in D12_5_xhead_mono D12_5_xhead_veto1_lat0_mono D12_5_xhead_veto1_lat1_mono D12_5_xhead_veto2_lat0_mono D12_5_xhead_veto2_lat1_mono D12_5_xhead_veto3_lat0_mono D12_5_xhead_veto3_lat1_mono D12_5b_plat1 D12_4d_hold_stay_23d D12_5_stay_e7; do
  ./rg16.sh $r D16w_${r#D12_} $M $O12 V13=ALL V14=ALL WitBreak=FALSE PiUrg=TRUE; done
# ---- R12-L4 under the v16 text, {7, 9}, horizon 126 (the big ones last)
X VWJ V16n_1_l4_e79_no_nd2 PGap48,TrackBrakeGap13 $L4 TMAX=126 "$E79" "$NO_ND2"
X VWJ V16_1_l4_e79 $IT $L4 TMAX=126 "$E79"
X VWJ V16n_1_l4_e79_tight47 PGap47 $L4 TMAX=126 "$E79"
X VWJ V16_1_l4_adv_e79 $IT $L4 TMAX=126 "$E79" 'HeldSig="adv"'
X VWJ V16_1_l4_hon_e79 $IT $L4 TMAX=126 "$E79" 'HeldSig="hon"'
X VWJ V16_1_nox_adv_e79 $IT $G4 D2NoX=TRUE TMAX=126 "$E79" 'HeldSig="adv"'
