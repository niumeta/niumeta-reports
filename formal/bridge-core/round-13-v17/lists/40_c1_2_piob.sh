#!/bin/bash
# C.1 #2 (v17): the P-i submission obligation as a RULE (V17 piob = CRV-NODE-13 v17 (d2)) instead of the scenario switch PiUrg.
# Replays of D16_12_xhead_veto3_lat1_mono_ns, the A group V16_n3_*, the witness-break configurations of R12-4.3 and the third
# branch of R12-4.4.  Negative control: without the obligation (V17 = {}) InvRecoverReachVeto / PB24 are violated again and
# the recovery grows with the horizon (84 d at horizon 112).
. 〈模型目录〉/v17/defs17.sh; export TMO=2400
R=D12o_5_xhead_veto3_lat1_mono_ns; T='V13=ALL V14=T17'
./rg17.sh $R D17n_12_veto3_noob_witok $M $O12 $T WitBreak=FALSE
./rg17.sh $R D17_12_veto3_ob_witok $M $O12 $T V17=ALL WitBreak=FALSE
./rg17.sh $R D17u_12_veto3_piurg_witok $M $O12 $T WitBreak=FALSE PiUrg=TRUE
./rg17.sh $R D17n_12_xhead_veto3_lat1_mono_ns_noob $M $O12 $T
C D17n_12_veto3_noob_witok=D16n_12_veto3_nopiurg_witok D17_12_veto3_ob_witok=D16_12_veto3_piurg_witok D17u_12_veto3_piurg_witok=D16_12_veto3_piurg_witok D17n_12_xhead_veto3_lat1_mono_ns_noob=D16_12_xhead_veto3_lat1_mono_ns
A='SunH=14 SunE=14 V10=ALL T0Stay=TRUE'
X VWT V17n_n3_noob_witok_pb24 PB24 $A "$NO_OB" TMAX=112
X VWT V17o_n3_noob_witok_track TrackRec,InvPiNotDisplaced $A "$NO_OB" TMAX=112
X VWT V17_n3_ob_witok_pb24 PB24,TrackRec,InvPiNotDisplaced $A TMAX=112
TEXT=170 X VWT V17u_n3_piurg_witok_pb24 PB24,TrackRec $A $PU TMAX=112
C V17n_n3_noob_witok_pb24=V16n_n3_nopiurg_witok_pb24 V17o_n3_noob_witok_track=V16o_n3_nopiurg_witok_track V17_n3_ob_witok_pb24=V16_n3_piurg_witok_pb24 V17u_n3_piurg_witok_pb24=V16_n3_piurg_witok_pb24
# ---- third branch (R12-4.4) under the rule
F D17p_4_third_reach TypeOK,PNoPiSmall $A TMAX=84
F D17_4_third_e7 TypeOK,TrackRec,TrackRec3,InvPiNotDisplaced $A TMAX=112
X VWT V17_4_third_e7_p24 P3B24,PB24,TrackRec,TrackRec3 $A TMAX=112
X VWT V17n_4_third_e7_p23 P3B23 $A TMAX=112
X VWT V17_4_third_e79 TrackRec,TrackRec3,InvPiNotDisplaced,P3B24,PB24 $A TMAX=112 "$E79"
C D17p_4_third_reach=D16p_4_third_reach D17_4_third_e7=D16_4_third_e7 V17_4_third_e7_p24=V16_4_third_e7_p24 V17n_4_third_e7_p23=V16n_4_third_e7_p23 V17_4_third_e79=V16_4_third_e79
# ---- witness chain may break (R12-4.3): under the rule the P-i is obligatory only while the matured read is usable
X VWT V17_3_a13_witbreak PB44,InvPiNotDisplaced,TrackRec,TrackRec3,TrackPid $A TMAX=84 WitBreak=TRUE
X VWT V17o_3_a13_witbreak_pb38 PB38 $A TMAX=84 WitBreak=TRUE
TEXT=170 X VWT V17u_3_a13_witbreak PB44,InvPiNotDisplaced,TrackRec,TrackRec3,TrackPid $A $PU TMAX=84 WitBreak=TRUE
X VWT V17o_3_a13_witbreak_noob InvPiNotDisplaced,TrackRec,TrackPid $A "$NO_OB" TMAX=84 WitBreak=TRUE
MCADD="PX44 == t0 >= 0 => now <= t0 + 44" ./rg17.sh D12c_a13_text_nodisp_track D17_3_a13_text_replay $M $O12 NoDispPi=FALSE $T V17=ALL INV=TypeOK,PX44,InvPiNotDisplaced,TrackRec,TrackPid
X VW0 V17_3_a13_witbreak_e79_t56 PB44,TrackRec $A TMAX=56 WitBreak=TRUE "$E79"
C V17_3_a13_witbreak=V16_3_a13_witbreak V17u_3_a13_witbreak=V16_3_a13_witbreak V17o_3_a13_witbreak_noob=V16o_3_a13_witbreak_nopiurg D17_3_a13_text_replay=D16_3_a13_text_replay V17_3_a13_witbreak_e79_t56=V16_3_a13_witbreak_e79_t56
# ---- "within one granule" read as the next day (PIL = 1): observation
X VWJ V17o_pil1_gap_e7 TrackBrakeGap13,PGap19,InvPiNotDisplaced $G4 TMAX=120 PIL=1
X VWJ V17o_pil1_l4_e7_t200 TrackBrakeGap13,PGap49,InvPiNotDisplaced $L4 TMAX=200 PIL=1
X VWT V17o_pil1_n3_pb25 PB25,TrackRec,TrackRec3 $A TMAX=112 PIL=1
X VWJ V17o_pil1_gap_e79 TrackBrakeGap13,PGap19,InvPiNotDisplaced $G4 TMAX=105 "$E79" PIL=1
