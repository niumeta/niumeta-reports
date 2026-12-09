#!/bin/bash
# C.1 #6 (b) positives of TLA-10 under V13 = ALL, part 4
cd 〈模型目录〉/v13
M=CoreV13D1Auth; O=CoreV12D1Auth
TMO=784 ./rg13.sh D12_5_xhead_veto3_lat1_mono D13b_5_xhead_veto3_lat1_mono $M $O V13=ALL
TMO=192 ./rg13.sh D12_5_xhead_fallback D13b_5_xhead_fallback $M $O V13=ALL
TMO=194 ./rg13.sh D12_5_fallback_pc1f D13b_5_fallback_pc1f $M $O V13=ALL
TMO=188 ./rg13.sh D12_5_fallback_reach D13b_5_fallback_reach $M $O V13=ALL
TMO=248 ./rg13.sh D12_5_stay_e79 D13b_5_stay_e79 $M $O V13=ALL
TMO=375 ./rg13.sh D12_5_stay_e7 D13b_5_stay_e7 $M $O V13=ALL
TMO=560 ./rg13.sh D12_5a_latest_e5_1 D13b_5a_latest_e5_1 $M $O V13=ALL
