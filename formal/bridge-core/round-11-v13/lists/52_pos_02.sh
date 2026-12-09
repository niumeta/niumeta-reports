#!/bin/bash
# C.1 #6 (b) positives of TLA-10 under V13 = ALL, part 2
cd 〈模型目录〉/v13
M=CoreV13D1Auth; O=CoreV12D1Auth
TMO=264 ./rg13.sh D12_3a_d2_e79 D13b_3a_d2_e79 $M $O V13=ALL
TMO=400 ./rg13.sh D12_3a_d2_e789 D13b_3a_d2_e789 $M $O V13=ALL
TMO=210 ./rg13.sh D12_4b_heldwitness_cap129 D13b_4b_heldwitness_cap129 $M $O V13=ALL
TMO=210 ./rg13.sh D12_4b_forged_never_held D13b_4b_forged_never_held $M $O V13=ALL
TMO=207 ./rg13.sh D12_4d_hold_forged_small_witok D13b_4d_hold_forged_small_witok $M $O V13=ALL
TMO=378 ./rg13.sh D12_4d_hold_forged_small D13b_4d_hold_forged_small $M $O V13=ALL
TMO=394 ./rg13.sh D12_4d_hold_cell_text_lit D13b_4d_hold_cell_text_lit $M $O V13=ALL
TMO=370 ./rg13.sh D12_4d_hold_stay_23d D13b_4d_hold_stay_23d $M $O V13=ALL
TMO=216 ./rg13.sh D12_4d_gap_held12 D13b_4d_gap_held12 $M $O V13=ALL
TMO=336 ./rg13.sh D12o_4d_hold_veto1 D13bo_4d_hold_veto1 $M $O V13=ALL
TMO=184 ./rg13.sh D12_5_xhead_mono D13b_5_xhead_mono $M $O V13=ALL
