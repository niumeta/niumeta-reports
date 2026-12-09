#!/bin/bash
# V248: the last two runs of list 41, moved to stream A (stream B defers them through .skip); t70 gets a 3 600 s limit (round 12: 2 169 s alone)
# V248: the small lists 50 / 60 / 61 share stream A; wait for their runners (by PID) so that the hour-long run does not starve them
for p in 687225 858412 1014428 $(awk "/A5/{print \$1}" 〈模型目录〉/v17/.pids); do tail --pid=$p -f /dev/null; done
. 〈模型目录〉/v17/defs17.sh; export TMO=2400
A='SunH=14 SunE=14 V10=ALL T0Stay=TRUE'
TMO=3600 TMOCAP=3600 X VW0 V17_3_a13_witbreak_e79_t70_v0 PB44,TrackRec $A TMAX=70 WitBreak=TRUE "$E79"
X VWJ V17_3_l4_witbreak_e7 InvPiNotDisplaced,InvFbNotPastHead,TrackBrakeGap13,TrackPid $L4 TMAX=126 WitBreak=TRUE
C V17_3_a13_witbreak_e79_t70_v0=V16_3_a13_witbreak_e79_t70_v0 V17_3_l4_witbreak_e7=V16_3_l4_witbreak_e7
