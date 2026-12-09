#!/bin/bash
# TLA-14 C.2 #3e (iii): the wide recovery bound with a breakable witness chain, {7, 9} to day 70, under PIL = 1 (PIL = 0 in round 13:
# V17_3_a13_witbreak_e79_t70_v0, 227 119 432 states, 44 d).  Same .cfg + PIL = 1; single-run limit 5 400 s.
. 〈模型目录〉/v19/defs19.sh
A='SunH=14 SunE=14 V10=ALL T0Stay=TRUE'
TMO=5400 TMOCAP=5400 X VW0 V19o_pil1_3_a13_witbreak_e79_t70 PB44,TrackRec $A TMAX=70 WitBreak=TRUE "$E79" PIL=1
