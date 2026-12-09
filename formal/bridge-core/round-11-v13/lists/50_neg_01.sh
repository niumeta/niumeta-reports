#!/bin/bash
# C.1 #6 (b) negatives / probes of TLA-9 / TLA-10 under V13 = ALL, part 1
cd 〈模型目录〉/v13
M=CoreV13D1Auth; O=CoreV12D1Auth
TMO=184 ./rg13.sh D12x_1_lead_ns_le_tp1 D13bx_1_lead_ns_le_tp1 $M $O V13=ALL
TMO=183 ./rg13.sh D12x_1_lead_ns_le_tp2 D13bx_1_lead_ns_le_tp2 $M $O V13=ALL
TMO=184 ./rg13.sh D12x_1_lead_ns_le_tp3 D13bx_1_lead_ns_le_tp3 $M $O V13=ALL
TMO=183 ./rg13.sh D12n_1_notime_lead D13bn_1_notime_lead $M $O V13=ALL
TMO=184 ./rg13.sh D12n_1_rev_lead D13bn_1_rev_lead $M $O V13=ALL
TMO=183 ./rg13.sh D12x_1c_d2tgt_le_lag0 D13bx_1c_d2tgt_le_lag0 $M $O V13=ALL
TMO=183 ./rg13.sh D12x_1c_d2tgt_le_lag1 D13bx_1c_d2tgt_le_lag1 $M $O V13=ALL
TMO=194 ./rg13.sh D12x_1c_d2tgt_le_lag3_exec D13bx_1c_d2tgt_le_lag3_exec $M $O V13=ALL
TMO=184 ./rg13.sh D12x_1c_d2tgt_le_lag0_exec D13bx_1c_d2tgt_le_lag0_exec $M $O V13=ALL
TMO=184 ./rg13.sh D12x_1c_d1tgt_d2cap_le D13bx_1c_d1tgt_d2cap_le $M $O V13=ALL
TMO=188 ./rg13.sh D12n_1c_d1cap_lag3_e9_tight D13bn_1c_d1cap_lag3_e9_tight $M $O V13=ALL
TMO=183 ./rg13.sh D12n_2_ep_strict_lt_tight D13bn_2_ep_strict_lt_tight $M $O V13=ALL
TMO=183 ./rg13.sh D12n_2_ep_ns_lt_tight D13bn_2_ep_ns_lt_tight $M $O V13=ALL
TMO=183 ./rg13.sh D12n_3a_d2_nopgenrole_advclear D13bn_3a_d2_nopgenrole_advclear $M $O V13=ALL
TMO=188 ./rg13.sh D12n_3a_d2_nopgenrole_devreach D13bn_3a_d2_nopgenrole_devreach $M $O V13=ALL
TMO=183 ./rg13.sh D12n_3_pgen_all_advclear D13bn_3_pgen_all_advclear $M $O V13=ALL
TMO=220 ./rg13.sh D12n_3_pgen_all_devreach D13bn_3_pgen_all_devreach $M $O V13=ALL
TMO=183 ./rg13.sh D12p_3b_land_reachable D13bp_3b_land_reachable $M $O V13=ALL
TMO=188 ./rg13.sh D12p_3b_redev_reachable D13bp_3b_redev_reachable $M $O V13=ALL
TMO=194 ./rg13.sh D12n_4a_noage_gap D13bn_4a_noage_gap $M $O V13=ALL
TMO=192 ./rg13.sh D12n_4a_v11hold_gap D13bn_4a_v11hold_gap $M $O V13=ALL
TMO=183 ./rg13.sh D12n_4b_noauth_heldwitness D13bn_4b_noauth_heldwitness $M $O V13=ALL
TMO=183 ./rg13.sh D12n_4b_v11hold_heldwitness D13bn_4b_v11hold_heldwitness $M $O V13=ALL
TMO=240 ./rg13.sh D12n_4_pi_disp_held D13bn_4_pi_disp_held $M $O V13=ALL
TMO=186 ./rg13.sh D12n_4_nohold_witok D13bn_4_nohold_witok $M $O V13=ALL
TMO=229 ./rg13.sh D12n_4_nohold_lit D13bn_4_nohold_lit $M $O V13=ALL
TMO=188 ./rg13.sh D12n_4_hold_void D13bn_4_hold_void $M $O V13=ALL
TMO=188 ./rg13.sh D12n_4_nohold_i64lit D13bn_4_nohold_i64lit $M $O V13=ALL
TMO=189 ./rg13.sh D12n_4c_nohold_witok D13bn_4c_nohold_witok $M $O V13=ALL
TMO=240 ./rg13.sh D12n_4c_nohold_lit D13bn_4c_nohold_lit $M $O V13=ALL
TMO=184 ./rg13.sh D12n_5_reuse_pc1f D13bn_5_reuse_pc1f $M $O V13=ALL
TMO=188 ./rg13.sh D12n_4c_hold_void D13bn_4c_hold_void $M $O V13=ALL
TMO=191 ./rg13.sh D12n_5_v13e3_bound23 D13bn_5_v13e3_bound23 $M $O V13=ALL
