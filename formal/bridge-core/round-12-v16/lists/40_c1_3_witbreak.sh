#!/bin/bash
# C.1 #3: nodisp2 while the witness chain may break (WitBreak: the matured read may stop for good at any moment): the wide
# recovery bound (expected <= 44 d; 38 d with the P-i proposed the day it is possible) and InvPiNotDisplaced (required only
# while the matured read is usable - pidis counts only then).  A group (recovery) and the R12-L4 scenario.
. 〈模型目录〉/v16/defs16.sh; export TMO=2400
# A group: Working may fall back, T0Stay; PiUrg on (G4) and off
X VWT V16_3_a13_witbreak PB44,InvPiNotDisplaced,TrackRec,TrackRec3,TrackPid $G4 T0Stay=TRUE TMAX=84 WitBreak=TRUE
X VWT V16n_3_a13_witbreak_pb37 PB38,InvPiNotDisplaced $G4 T0Stay=TRUE TMAX=84 WitBreak=TRUE
X VWT V16_3_a13_witbreak_e79 PB44,InvPiNotDisplaced,TrackRec,TrackRec3,TrackPid $G4 T0Stay=TRUE TMAX=84 WitBreak=TRUE "$E79"
X VWT V16o_3_a13_witbreak_nopiurg InvPiNotDisplaced,TrackRec,TrackPid $G4 PiUrg=FALSE T0Stay=TRUE TMAX=84 WitBreak=TRUE
MCADD="PX44 == t0 >= 0 => now <= t0 + 44" ./rg16.sh D12c_a13_text_nodisp_track D16_3_a13_text_replay $M $O12 NoDispPi=FALSE V13=ALL V14=ALL PiUrg=TRUE INV=TypeOK,PX44,InvPiNotDisplaced,TrackRec,TrackPid
MCADD="PX44 == t0 >= 0 => now <= t0 + 44" ./rg16.sh D12c_a13_text_nodisp_track D16o_3_a13_text_replay_nopiurg $M $O12 NoDispPi=FALSE V13=ALL V14=ALL INV=TypeOK,InvPiNotDisplaced,TrackRec,TrackPid
# brake gap with a breakable witness chain, no captured domain
X VWJ V16o_3_gap_e79_witbreak InvPiNotDisplaced,InvFbNotPastHead,TrackBrakeGap13,TrackPid $G4 TMAX=105 "$E79" WitBreak=TRUE
# R12-L4 with a breakable witness chain (TLA-11: text 1.17e8 unfinished; candidate not run)
X VWJ V16_3_l4_witbreak_e7 InvPiNotDisplaced,InvFbNotPastHead,TrackBrakeGap13,TrackPid $L4 TMAX=126 WitBreak=TRUE
TMO=3600 X VWJ V16_3_l4_witbreak_e79 InvPiNotDisplaced,InvFbNotPastHead,TrackBrakeGap13,TrackPid $L4 TMAX=126 "$E79" WitBreak=TRUE
