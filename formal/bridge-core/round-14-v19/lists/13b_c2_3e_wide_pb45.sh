#!/bin/bash
# TLA-14 C.2 #3e (iii), follow-up: V19o_pil1_3_a13_witbreak_e79_t70 VIOLATED PB44 (recovery <= 44 d) under PIL = 1.  Measure the
# bound: the same configuration against PB45 / PB46 (TrackRec gives the maximum reached).  Limit 5 400 s.
. 〈模型目录〉/v19/defs19.sh
PP="$PP
PB46 == t0 >= 0 => now <= t0 + 46"
A='SunH=14 SunE=14 V10=ALL T0Stay=TRUE'
TMO=5400 TMOCAP=5400 X VW0 V19o_pil1_3_a13_witbreak_e79_t70_pb45 PB45,TrackRec $A TMAX=70 WitBreak=TRUE "$E79" PIL=1
