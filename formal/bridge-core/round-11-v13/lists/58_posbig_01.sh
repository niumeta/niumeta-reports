#!/bin/bash
# C.1 #6 (b) large positives of TLA-10 under V13 = ALL, part 1
cd 〈模型目录〉/v13
M=CoreV13D1Auth; O=CoreV12D1Auth
TMO=1221 ./rg13.sh D12_3b_spring_capto28_iso D13b_3b_spring_capto28_iso $M $O V13=ALL
