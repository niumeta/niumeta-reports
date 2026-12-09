#!/bin/bash
# C.1 #6 (b) large positives of TLA-10 under V13 = ALL: the combined run of C.1 #8 and the stop over-approximation of C.1 #9
cd 〈模型目录〉/v13
M=CoreV13D1Auth; O=CoreV12D1Auth
TMO=2400 ./rg13.sh D12_8b_pii_then_piii D13b_8b_pii_then_piii $M $O V13=ALL
TMO=1500 ./rg13.sh D12_9_stop_t63 D13b_9_stop_t63 $M $O V13=ALL
