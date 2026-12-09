#!/bin/bash
# V248: "within one granule (< 1 d)" read as the next day step (PIL = 1) on the configurations list 40 did not cover:
# witness chain may break (constant 7 d; {7, 9} to day 56) and R12-L4 {7, 9}.  Observation (C.4 #60: do the disclosed numbers move?).
. 〈模型目录〉/v17/defs17.sh; export TMO=2400
PP="$PP
PB39 == t0 >= 0 => now <= t0 + 39"
A='SunH=14 SunE=14 V10=ALL T0Stay=TRUE'
X VWT V17o_pil1_3_a13_witbreak PB39,TrackRec,TrackRec3 $A TMAX=84 WitBreak=TRUE PIL=1
X VW0 V17o_pil1_3_a13_witbreak_e79_t56 PB45,TrackRec $A TMAX=56 WitBreak=TRUE "$E79" PIL=1
X VWJ V17o_pil1_l4_e79 TrackBrakeGap13,PGap49,InvPiNotDisplaced $L4 TMAX=126 "$E79" PIL=1
