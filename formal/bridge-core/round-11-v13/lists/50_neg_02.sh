#!/bin/bash
# C.1 #6 (b) negatives / probes of TLA-9 / TLA-10 under V13 = ALL, part 2
cd 〈模型目录〉/v13
M=CoreV13D1Auth; O=CoreV12D1Auth
TMO=418 ./rg13.sh D12n_4c_pi_disp_held D13bn_4c_pi_disp_held $M $O V13=ALL
TMO=183 ./rg13.sh D12n_5_anysig_fallback D13bn_5_anysig_fallback $M $O V13=ALL
TMO=186 ./rg13.sh D12n_5_noxhead_pick_oldest D13bn_5_noxhead_pick_oldest $M $O V13=ALL
TMO=184 ./rg13.sh D12n_5_nod2x D13bn_5_nod2x $M $O V13=ALL
TMO=188 ./rg13.sh D12n_4d_nohold_witok D13bn_4d_nohold_witok $M $O V13=ALL
TMO=234 ./rg13.sh D12n_4d_nohold_lit D13bn_4d_nohold_lit $M $O V13=ALL
TMO=188 ./rg13.sh D12n_4d_hold_void D13bn_4d_hold_void $M $O V13=ALL
TMO=188 ./rg13.sh D12n_5a_oldfinal_pc1 D13bn_5a_oldfinal_pc1 $M $O V13=ALL
TMO=186 ./rg13.sh D12n_7_cos_noage D13bn_7_cos_noage $M $O V13=ALL
TMO=183 ./rg13.sh D12n_8_v11_heldwitness D13bn_8_v11_heldwitness $M $O V13=ALL
TMO=184 ./rg13.sh D12n_8_d2_v11 D13bn_8_d2_v11 $M $O V13=ALL
TMO=184 ./rg13.sh D12ban_11_nod2w_foundation D13bban_11_nod2w_foundation $M $O V13=ALL
TMO=183 ./rg13.sh D12ban_12_nodl D13bban_12_nodl $M $O V13=ALL
TMO=186 ./rg13.sh D12ban_12_nolatch D13bban_12_nolatch $M $O V13=ALL
TMO=186 ./rg13.sh D12ban_13_rec_displace_inwindow D13bban_13_rec_displace_inwindow $M $O V13=ALL
TMO=186 ./rg13.sh D12ban_13_rec_matured D13bban_13_rec_matured $M $O V13=ALL
TMO=188 ./rg13.sh D12ban_13_rec_nod2 D13bban_13_rec_nod2 $M $O V13=ALL
TMO=186 ./rg13.sh D12ban_13_rec_noself D13bban_13_rec_noself $M $O V13=ALL
TMO=188 ./rg13.sh D12ban_13_rule4 D13bban_13_rule4 $M $O V13=ALL
TMO=184 ./rg13.sh D12ban_1_v9rotate_forged D13bban_1_v9rotate_forged $M $O V13=ALL
TMO=186 ./rg13.sh D12ban_1_v9rotate_witok D13bban_1_v9rotate_witok $M $O V13=ALL
TMO=186 ./rg13.sh D12ban_2_v9rotate_sunset D13bban_2_v9rotate_sunset $M $O V13=ALL
TMO=183 ./rg13.sh D12ban_3_v9rotate_forgedboot D13bban_3_v9rotate_forgedboot $M $O V13=ALL
TMO=189 ./rg13.sh D12ban_6_nodisp_mono D13bban_6_nodisp_mono $M $O V13=ALL
TMO=186 ./rg13.sh D12ban_6_pi_displaces D13bban_6_pi_displaces $M $O V13=ALL
TMO=183 ./rg13.sh D12bn_13_any_honest_d2_hardcap D13bbn_13_any_honest_d2_hardcap $M $O V13=ALL
TMO=223 ./rg13.sh D12bn_13_any_honest_d2_piii D13bbn_13_any_honest_d2_piii $M $O V13=ALL
TMO=183 ./rg13.sh D12bn_13_any_honest_d2_rotate D13bbn_13_any_honest_d2_rotate $M $O V13=ALL
TMO=183 ./rg13.sh D12bn_13_d2cap_rotate_d2open D13bbn_13_d2cap_rotate_d2open $M $O V13=ALL
TMO=199 ./rg13.sh D12bn_1_noxchk_deadsafe D13bbn_1_noxchk_deadsafe $M $O V13=ALL
TMO=184 ./rg13.sh D12bn_1_pgen_all_advclear D13bbn_1_pgen_all_advclear $M $O V13=ALL
TMO=216 ./rg13.sh D12bn_1_pgen_all_devreach D13bbn_1_pgen_all_devreach $M $O V13=ALL
TMO=183 ./rg13.sh D12bn_1_recHash_advclear D13bbn_1_recHash_advclear $M $O V13=ALL
