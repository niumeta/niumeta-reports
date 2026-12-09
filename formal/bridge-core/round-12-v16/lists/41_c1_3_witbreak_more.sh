#!/bin/bash
# C.1 #3, the two long witness-break runs of list 40 with a smaller budget (they are bounded either way) and an adjacent
# shorter horizon each (put on .skip in list 40 before they started; budget).
. 〈模型目录〉/v16/defs16.sh; export TMO=1200 NOSKIP=1
IW=InvPiNotDisplaced,InvFbNotPastHead,TrackBrakeGap13,TrackPid
# A group, epoch lengths {7, 9}: V16_3_a13_witbreak_e79 (horizon 84) stopped at the limit with NEWREC = 44 (38 at constant
# 7-day epochs): shorter horizons, exhaustive
X VWT V16_3_a13_witbreak_e79_t56 PB44,InvPiNotDisplaced,TrackRec,TrackRec3,TrackPid $G4 T0Stay=TRUE TMAX=56 WitBreak=TRUE "$E79"
X VWT V16_3_a13_witbreak_e79_t66 PB44,InvPiNotDisplaced,TrackRec,TrackRec3,TrackPid $G4 T0Stay=TRUE TMAX=66 WitBreak=TRUE "$E79"
X VWJ V16_3_l4_witbreak_e79_t84 $IW $L4 TMAX=84 "$E79" WitBreak=TRUE
X VWJ V16o_3_gap_e79_witbreak_t77 $IW $G4 TMAX=77 "$E79" WitBreak=TRUE
X VWJ V16_3_l4_witbreak_e79 $IW $L4 TMAX=126 "$E79" WitBreak=TRUE
X VWJ V16o_3_gap_e79_witbreak $IW $G4 TMAX=105 "$E79" WitBreak=TRUE
