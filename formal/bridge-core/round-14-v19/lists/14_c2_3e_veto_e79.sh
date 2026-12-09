#!/bin/bash
# TLA-14 C.2 #3e (ii) / #8: the voided veto that keeps the cell (VK = 1) under {7, 9} to day 105, v17 text, PIL = 0 and PIL = 1.
# Never run before (round 12 withdrew it); single-run limit 3 600 s each - bounded results are reported as such.
. 〈模型目录〉/v19/defs19.sh
IO=InvPiNotDisplaced,InvFbNotPastHead,TrackBrakeGap13,TrackPid
TMO=3600 TMOCAP=3600 X VWJ V19o_pil1_veto1_e79 $IO $G4 TMAX=105 "$E79" VK=1 PIL=1
# (PIL = 0 at {7, 9}: not run - estimated ~1.3e9 states under the VIEW (constant 7 d: 16.9e6, x ~80 for {7, 9}); only the PIL = 1 run is
# given a bounded hour, the worst-case reading being the one the disclosure uses)
