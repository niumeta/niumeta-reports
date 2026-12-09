#!/bin/bash
# C.1 #6 (b) positives of TLA-10 under V13 = ALL, part 8
cd 〈模型目录〉/v13
M=CoreV13D1Auth; O=CoreV12D1Auth
TMO=317 ./rg13.sh D12ba_13_regbug_d2honest D13bba_13_regbug_d2honest $M $O V13=ALL
TMO=316 ./rg13.sh D12ba_13_text D13bba_13_text $M $O V13=ALL
TMO=316 ./rg13.sh D12ba_1_stay D13bba_1_stay $M $O V13=ALL
TMO=200 ./rg13.sh D12ba_1_stay_witok D13bba_1_stay_witok $M $O V13=ALL
TMO=189 ./rg13.sh D12ba_2_forged129_sunset D13bba_2_forged129_sunset $M $O V13=ALL
TMO=210 ./rg13.sh D12ba_3_forgedboot_sunh D13bba_3_forgedboot_sunh $M $O V13=ALL
TMO=200 ./rg13.sh D12ba_6_cell_mono D13bba_6_cell_mono $M $O V13=ALL
TMO=316 ./rg13.sh D12ba_6_cell_text D13bba_6_cell_text $M $O V13=ALL
TMO=204 ./rg13.sh D12ba_6_cell_witok D13bba_6_cell_witok $M $O V13=ALL
