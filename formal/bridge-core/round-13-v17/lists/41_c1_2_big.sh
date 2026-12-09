#!/bin/bash
# C.1 #2 (v17), the large replays under the rule: the wide bound with a breakable witness chain (veto3 replay; A group {7, 9}
# to day 70), R12-L4 + witness break (constant 7-day epochs)
. 〈模型目录〉/v17/defs17.sh; export TMO=2400
R=D12o_5_xhead_veto3_lat1_mono_ns; T='V13=ALL V14=T17'
A='SunH=14 SunE=14 V10=ALL T0Stay=TRUE'
MCADD='PX44v == t0 >= 0 => now <= t0 + 44 + (VK - vleft) * (3 + VLAT)' ./rg17.sh $R D17_12_veto3_ob_wide $M $O12 $T V17=ALL INV=TypeOK,PX44v,TrackRec
X VW0 V17_3_a13_witbreak_e79_t70_v0 PB44,TrackRec $A TMAX=70 WitBreak=TRUE "$E79"
X VWJ V17_3_l4_witbreak_e7 InvPiNotDisplaced,InvFbNotPastHead,TrackBrakeGap13,TrackPid $L4 TMAX=126 WitBreak=TRUE
C D17_12_veto3_ob_wide=D16_12_veto3_piurg_wide V17_3_a13_witbreak_e79_t70_v0=V16_3_a13_witbreak_e79_t70_v0 V17_3_l4_witbreak_e7=V16_3_l4_witbreak_e7
