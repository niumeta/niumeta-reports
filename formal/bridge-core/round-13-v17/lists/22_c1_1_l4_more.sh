#!/bin/bash
# C.1 #1 (v17), R12-L4 remaining two variants (honest submitter; honest D2 whose execution co-signature never arrives)
. 〈模型目录〉/v17/defs17.sh; export TMO=2400
IT=InvPiNotDisplaced,PPiOnTime,PGap48,InvFbNotPastHead,TrackBrakeGap13,TrackPid
X VWJ V17_1_nox_adv_e79 $IT $G4 D2NoX=TRUE TMAX=126 "$E79" 'HeldSig="adv"'
X VWJ V17_1_l4_hon_e79 $IT $L4 TMAX=126 "$E79" 'HeldSig="hon"'
C V17_1_nox_adv_e79=V16_1_nox_adv_e79 V17_1_l4_hon_e79=V16_1_l4_hon_e79
