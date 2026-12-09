#!/bin/bash
# C.1 #3: the wide recovery bound at epoch lengths {7, 9} with a breakable witness chain.  V16_3_a13_witbreak_e79 (horizon
# 84) and _t66 stopped at their limits (NEWREC 44 / 41, PB44 not violated).  One more attempt with the smallest view that
# the property needs (VW + t0 only) at horizon 70 (t0 <= 26 + 44).
. 〈模型目录〉/v16/defs16.sh; export TMO=2400
VW0="VW0 == <<$VWB, t0>>"
X VW0 V16_3_a13_witbreak_e79_t70_v0 PB44,TrackRec $G4 T0Stay=TRUE TMAX=70 WitBreak=TRUE "$E79"
