#!/bin/bash
# C.1 #6 (b) positives of TLA-10 under V13 = ALL, part 7
cd 〈模型目录〉/v13
M=CoreV13D1Auth; O=CoreV12D1Auth
TMO=391 ./rg13.sh D12b_9_cell_ownrec D13bb_9_cell_ownrec $M $O V13=ALL
TMO=392 ./rg13.sh D12b_9_cell_ownrec_cap D13bb_9_cell_ownrec_cap $M $O V13=ALL
TMO=252 ./rg13.sh D12b_a_1_stay_e79 D13bb_a_1_stay_e79 $M $O V13=ALL
TMO=274 ./rg13.sh D12ba_11b_d2closed_d2cap D13bba_11b_d2closed_d2cap $M $O V13=ALL
TMO=212 ./rg13.sh D12ba_11b_d2open_nofoundation D13bba_11b_d2open_nofoundation $M $O V13=ALL
TMO=413 ./rg13.sh D12ba_11_d2closed_twodomain D13bba_11_d2closed_twodomain $M $O V13=ALL
TMO=220 ./rg13.sh D12ba_12_h28_e35_a D13bba_12_h28_e35_a $M $O V13=ALL
TMO=200 ./rg13.sh D12ba_12_h28_e56_cap D13bba_12_h28_e56_cap $M $O V13=ALL
TMO=191 ./rg13.sh D12ba_12_h35_e35_b D13bba_12_h35_e35_b $M $O V13=ALL
TMO=264 ./rg13.sh D12ba_12_h35_e35_grad_cap D13bba_12_h35_e35_grad_cap $M $O V13=ALL
TMO=204 ./rg13.sh D12ba_12_h42_e35_a D13bba_12_h42_e35_a $M $O V13=ALL
TMO=392 ./rg13.sh D12ba_13_cap D13bba_13_cap $M $O V13=ALL
TMO=184 ./rg13.sh D12ba_13_coop_fast D13bba_13_coop_fast $M $O V13=ALL
TMO=197 ./rg13.sh D12ba_13_exit D13bba_13_exit $M $O V13=ALL
