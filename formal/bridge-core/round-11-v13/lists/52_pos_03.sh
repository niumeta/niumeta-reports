#!/bin/bash
# C.1 #6 (b) positives of TLA-10 under V13 = ALL, part 3
cd 〈模型目录〉/v13
M=CoreV13D1Auth; O=CoreV12D1Auth
TMO=301 ./rg13.sh D12_5_xhead_veto1_lat0_mono D13b_5_xhead_veto1_lat0_mono $M $O V13=ALL
TMO=300 ./rg13.sh D12_5_xhead_veto1_lat1_mono D13b_5_xhead_veto1_lat1_mono $M $O V13=ALL
TMO=460 ./rg13.sh D12_5_xhead_veto2_lat0_mono D13b_5_xhead_veto2_lat0_mono $M $O V13=ALL
TMO=544 ./rg13.sh D12_5_xhead_veto2_lat1_mono D13b_5_xhead_veto2_lat1_mono $M $O V13=ALL
TMO=623 ./rg13.sh D12_5_xhead_veto3_lat0_mono D13b_5_xhead_veto3_lat0_mono $M $O V13=ALL
