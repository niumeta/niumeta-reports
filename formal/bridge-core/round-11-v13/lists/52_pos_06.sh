#!/bin/bash
# C.1 #6 (b) positives of TLA-10 under V13 = ALL, part 6
cd 〈模型目录〉/v13
M=CoreV13D1Auth; O=CoreV12D1Auth
TMO=840 ./rg13.sh D12b_6_ovh_grad_cap D13bb_6_ovh_grad_cap $M $O V13=ALL
TMO=413 ./rg13.sh D12_7_cos D13b_7_cos $M $O V13=ALL
TMO=184 ./rg13.sh D12o_7_approve_old_reachable D13bo_7_approve_old_reachable $M $O V13=ALL
TMO=189 ./rg13.sh D12_8_d2_pii_pi D13b_8_d2_pii_pi $M $O V13=ALL
TMO=325 ./rg13.sh D12_9_nostop_t63 D13b_9_nostop_t63 $M $O V13=ALL
TMO=184 ./rg13.sh D12b_13_d212_d2closed_d2cap D13bb_13_d212_d2closed_d2cap $M $O V13=ALL
TMO=191 ./rg13.sh D12b_13_d212_d2open_d2cap D13bb_13_d212_d2open_d2cap $M $O V13=ALL
TMO=247 ./rg13.sh D12b_13_d212_honest_d2 D13bb_13_d212_honest_d2 $M $O V13=ALL
TMO=200 ./rg13.sh D12b_7_cap129_small_stay D13bb_7_cap129_small_stay $M $O V13=ALL
TMO=197 ./rg13.sh D12b_4_heldwitness_cap129 D13bb_4_heldwitness_cap129 $M $O V13=ALL
