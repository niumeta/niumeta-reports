#!/bin/bash
# C.1 #5 follow-up: the key-change runs of list 40 (four key-change days x five seats) are too large for 900 s; one
# key-change day right after the last boundary before the cut (the case that matters: change the key after the last roster)
cd 〈模型目录〉/v13; export TMO=900
I=TypeOK,InvI15,InvI79
./bk13.sh B13_text_bykey_id_rk22 $I "" 'RK={22}' 'XD={20, 21, 22}' 'CUTS={23}'
./bk13.sh B13n_bykey_rk22 $I "" 'KeyMode="key"' 'RK={22}' 'XD={20, 21, 22}' 'CUTS={23}'
./bk13.sh B13_text_bykey_id_rk15 $I "" 'RK={15}' 'XD={13, 14, 15}' 'CUTS={16, 17}'
./bk13.sh B13n_bykey_rk15 $I "" 'KeyMode="key"' 'RK={15}' 'XD={13, 14, 15}' 'CUTS={16, 17}'
