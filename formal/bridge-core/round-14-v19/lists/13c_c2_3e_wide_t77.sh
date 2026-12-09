#!/bin/bash
# TLA-14 C.2 #3e (iii), follow-up 2: the violation of PB44 under PIL = 1 ends exactly at the horizon (t0 = 25, recovery on day 70 =
# TMAX).  Same configuration with the horizon moved to day 77, against PB45 (TrackRec gives the maximum reached).  Limit 2 h.
. 〈模型目录〉/v19/defs19.sh
A='SunH=14 SunE=14 V10=ALL T0Stay=TRUE'
TMO=7200 TMOCAP=7200 X VW0 V19o_pil1_3_a13_witbreak_e79_t77_pb45 PB45,TrackRec $A TMAX=77 WitBreak=TRUE "$E79" PIL=1
