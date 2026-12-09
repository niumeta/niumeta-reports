#!/bin/bash
# C.1 #6 (b) large positives of TLA-10 under V13 = ALL, part 3
cd 〈模型目录〉/v13
M=CoreV13D1Auth; O=CoreV12D1Auth
TMO=2362 ./rg13.sh D12_8b_pii_then_piii D13b_8b_pii_then_piii $M $O V13=ALL
