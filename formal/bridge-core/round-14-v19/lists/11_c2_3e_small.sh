#!/bin/bash
# TLA-14 C.2 #3e (i)(ii), the small ones: PIL = 1 ("within one granule" read as the next day step) on the branches round 13 did not
# measure.  (i) execution co-signature late XLAT in {1, 2, 3}, constant 7 d (full graph) and {7, 9} (VIEW);  (ii) the voided veto that
# keeps the cell (VK = 1; v16/lists/21_c1_1_veto.sh, never run under the v17 text), constant 7 d, PIL = 0 and 1.
. 〈模型目录〉/v19/defs19.sh; export TMO=2400
IO=InvPiNotDisplaced,InvFbNotPastHead,TrackBrakeGap13,TrackPid
for x in 1 2 3; do F D19o_pil1_xlat${x}_e7 TypeOK,$IO $G4 TMAX=140 XLAT=$x PIL=1; done
for x in 1 2 3; do X VWJ V19o_pil1_xlat${x}_e79 $IO $G4 TMAX=105 "$E79" XLAT=$x PIL=1; done
X VWJ V19o_veto1_e7 $IO $G4 TMAX=140 VK=1
X VWJ V19o_pil1_veto1_e7 $IO $G4 TMAX=140 VK=1 PIL=1
