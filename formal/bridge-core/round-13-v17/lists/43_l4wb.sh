#!/bin/bash
# V248: the second run of list 42 on stream B, then the comparison of both with round 12
. 〈模型目录〉/v17/defs17.sh; export TMO=2400
X VWJ V17_3_l4_witbreak_e7 InvPiNotDisplaced,InvFbNotPastHead,TrackBrakeGap13,TrackPid $L4 TMAX=126 WitBreak=TRUE
C V17_3_a13_witbreak_e79_t70_v0=V16_3_a13_witbreak_e79_t70_v0 V17_3_l4_witbreak_e7=V16_3_l4_witbreak_e7
