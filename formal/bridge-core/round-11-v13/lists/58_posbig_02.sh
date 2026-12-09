#!/bin/bash
# C.1 #6 (b) large positives of TLA-10 under V13 = ALL, part 2
cd 〈模型目录〉/v13
M=CoreV13D1Auth; O=CoreV12D1Auth
TMO=1816 ./rg13.sh D12o_5_xhead_veto3_lat1_mono_ns D13bo_5_xhead_veto3_lat1_mono_ns $M $O V13=ALL
