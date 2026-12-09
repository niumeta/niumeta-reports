#!/bin/bash
# C.1 #5, pending item M variant A (the five runs of list 40 failed on a quoting error of the list: no result).
# s6: never in a D1 roster but in the witness set; s5: in both; s1..s4: D1 only (symmetric).
cd 〈模型目录〉/v13; export TMO=900
I=TypeOK,InvI15,InvI79
S='Seats={s1, s2, s3, s4, s5, s6}'; D='D1S={s1, s2, s3, s4, s5}'; WS='WS={s5, s6}'; export PERM='{s1, s2, s3, s4}'
./bk13.sh B13_m_max $I,InvWitEv "" "$S" "$D" "$WS"
./bk13.sh B13n_m_d1only TypeOK,InvWitEv "" "$S" "$D" "$WS" 'WMode="d1only"'
./bk13.sh B13_m_d1only_crv $I "" "$S" "$D" "$WS" 'WMode="d1only"'
./bk13.sh B13n_m_min $I,InvWitEv "" "$S" "$D" "$WS" 'WMode="min"'
./bk13.sh B13n_m_wu32 TypeOK,InvWitEv "" "$S" "$D" "$WS" WU=32
./bk13.sh B13_m_max_d1_drift1 $I,InvWitEv "" "$S" "$D" "$WS" DELTA=1 DRIFT=1
