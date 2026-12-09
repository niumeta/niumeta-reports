#!/bin/bash
# C.1 #6 (b) positives of TLA-10 under V13 = ALL, part 5
cd 〈模型目录〉/v13
M=CoreV13D1Auth; O=CoreV12D1Auth
TMO=605 ./rg13.sh D12_5a_latest_e5_26 D13b_5a_latest_e5_26 $M $O V13=ALL
TMO=655 ./rg13.sh D12_5b_plat1 D13b_5b_plat1 $M $O V13=ALL
TMO=199 ./rg13.sh D12o_5a_oldfinal_nosigkeep D13bo_5a_oldfinal_nosigkeep $M $O V13=ALL
TMO=186 ./rg13.sh D12o_5b_plat1_23 D13bo_5b_plat1_23 $M $O V13=ALL
TMO=245 ./rg13.sh D12b_6_ovh_cap D13bb_6_ovh_cap $M $O V13=ALL
TMO=244 ./rg13.sh D12b_6_ovh_nocoop D13bb_6_ovh_nocoop $M $O V13=ALL
TMO=184 ./rg13.sh D12b_6_ovh_coop D13bb_6_ovh_coop $M $O V13=ALL
TMO=192 ./rg13.sh D12b_6_regout_window D13bb_6_regout_window $M $O V13=ALL
