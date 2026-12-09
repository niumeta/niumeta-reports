#!/bin/bash
# TLA-14 C.2 #3e (iii), follow-up 3: the horizon-77 run of list 13c reaches its 2 h limit with the last BFS levels (the days next to
# the horizon - exactly where a recovery longer than 45 d would show) still on the queue.  Same configuration, limit 3 h 20 min.
. 〈模型目录〉/v19/defs19.sh
A='SunH=14 SunE=14 V10=ALL T0Stay=TRUE'
TMO=12000 TMOCAP=12000 X VW0 V19o_pil1_3_a13_witbreak_e79_t77_pb45_long PB45,TrackRec $A TMAX=77 WitBreak=TRUE "$E79" PIL=1
