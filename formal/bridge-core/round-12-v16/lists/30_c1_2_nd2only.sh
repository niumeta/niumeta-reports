#!/bin/bash
# C.1 #2: is nodisp2 ALONE enough (the v16 text WITHOUT the original rule (d): V13 without "nodisp")?  Same properties as
# C.1 #1.  (TLA-11 V13c_2_l4_nd2only_e79 was not run.)
. 〈模型目录〉/v16/defs16.sh; export TMO=2400
IG=InvBrakeGapTotal,InvPiNotDisplaced,InvFbNotPastHead,TrackBrakeGap13,TrackPid
IT=InvPiNotDisplaced,PPiOnTime,PGap48,InvFbNotPastHead,TrackBrakeGap13,TrackPid
F D16_2_gap_e7_nd2only TypeOK,$IG $G4 TMAX=120 "$NO_D"
F D16_2_l4_e7_t200_nd2only TypeOK,$IT $L4 TMAX=200 "$NO_D"
X VWJ V16_2_gap_e79_nd2only $IG $G4 TMAX=105 "$E79" "$NO_D"
X VWJ V16_2_gap_e79_adv_nd2only $IG $G4 TMAX=105 "$E79" 'HeldSig="adv"' "$NO_D"
X VWJ V16_2_gap_e79_hon_nd2only $IG $G4 TMAX=105 "$E79" 'HeldSig="hon"' "$NO_D"
# recovery (A group, witness chain intact / may break) without (d)
X VWT V16_2_a6_witok_nd2only PB24,InvPiNotDisplaced,TrackRec $G4 T0Stay=TRUE TMAX=112 "$NO_D"
X VWT V16_2_a13_witbreak_nd2only PB44,TrackRec,TrackPid $G4 T0Stay=TRUE TMAX=84 WitBreak=TRUE "$NO_D"
X VWJ V16_2_l4_e79_nd2only $IT $L4 TMAX=126 "$E79" "$NO_D"
X VWJ V16_2_l4_adv_e79_nd2only $IT $L4 TMAX=126 "$E79" 'HeldSig="adv"' "$NO_D"
X VWJ V16_2_nox_adv_e79_nd2only $IT $G4 D2NoX=TRUE TMAX=126 "$E79" 'HeldSig="adv"' "$NO_D"
