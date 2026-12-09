#!/bin/bash
# C.1 #1 (v17), the large ones: R12-L4 (captured D2 that never gives the execution co-signature) under the v17 text, {7, 9},
# horizon 126.  Compared with round 12 (rotmono on, PiUrg).
. 〈模型目录〉/v17/defs17.sh; export TMO=2400
IT=InvPiNotDisplaced,PPiOnTime,PGap48,InvFbNotPastHead,TrackBrakeGap13,TrackPid
X VWJ V17n_1_l4_e79_no_nd2 PGap48,TrackBrakeGap13 $L4 TMAX=126 "$E79" "$NO_ND2"
X VWJ V17_1_l4_e79 $IT $L4 TMAX=126 "$E79"
X VWJ V17n_1_l4_e79_tight47 PGap47 $L4 TMAX=126 "$E79"
X VWJ V17_1_l4_adv_e79 $IT $L4 TMAX=126 "$E79" 'HeldSig="adv"'
C V17n_1_l4_e79_no_nd2=V16n_1_l4_e79_no_nd2 V17_1_l4_e79=V16_1_l4_e79 V17n_1_l4_e79_tight47=V16n_1_l4_e79_tight47 V17_1_l4_adv_e79=V16_1_l4_adv_e79
