#!/bin/bash
# C.1 #4: (e5) and E5 = 3 (note 24 v13; R12-L8; O10-2): the 3-day proposal co-signature has the format of an execution
# co-signature.  (1) E5 in {1, 3} with lingering execution signatures (SigKeep; TLA-10 D12_5a_latest_e5_1 constants);
# (2) PSigX: the proposal co-signature itself (rec_p, signing day + 3 d) counts as an execution co-signature.
cd 〈模型目录〉/v13; export TMO=1200
B="SunH=14 SunE=14 TMAX=84 V10=ALL SigKeep=TRUE"; XA='XSelf="any"'
TEXT=1 ./d1w.sh D13n_4_e5_26_pc1f TypeOK,PC1f "" $B "$XA" E5=26
TEXT=1 ./d1w.sh D13_4_e5_1 TypeOK,PC1,PC1f,InvWriteFresh,InvNoRegress,InvFbNotPastHead "" $B "$XA" E5=1
TEXT=1 ./d1w.sh D13_4_e5_3 TypeOK,PC1,PC1f,InvWriteFresh,InvNoRegress,InvFbNotPastHead "" $B "$XA" E5=3
TEXT=1 ./d1w.sh D13o_4_e5_4 TypeOK,PC1,PC1f "" $B "$XA" E5=4
TEXT=1 ./d1w.sh D13o_4_e5_7 TypeOK,PC1,PC1f "" $B "$XA" E5=7
TEXT=12 ./d1w.sh D13o_4_e5_3_v12text TypeOK,PC1,PC1f "" $B "$XA" E5=3
TEXT=1 ./d1w.sh D13_4_e5_1_psigx TypeOK,PC1,PC1f,InvWriteFresh,InvNoRegress "" $B "$XA" E5=1 PSigX=TRUE
TEXT=1 ./d1w.sh D13_4_psigx_nosigkeep TypeOK,PC1,PC1f,InvWriteFresh,InvNoRegress "" $B "$XA" SigKeep=FALSE PSigX=TRUE
TEXT=1 ./d1w.sh D13_4_psigx_held TypeOK,PC1,PC1f,InvWriteFresh,InvNoRegress "" $B "$XA" E5=1 PSigX=TRUE 'HeldSig="adv"'
TEXT=1 ./d1w.sh D13_4_e5_3_e79 TypeOK,PC1,PC1f "" $B "$XA" E5=3 'ELEN={7, 9}' TMAX=70
