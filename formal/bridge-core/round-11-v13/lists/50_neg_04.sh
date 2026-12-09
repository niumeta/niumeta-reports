#!/bin/bash
# C.1 #6 (b) negatives / probes of TLA-9 / TLA-10 under V13 = ALL, part 4
cd 〈模型目录〉/v13
M=CoreV13D1Auth; O=CoreV12D1Auth
TMO=186 ./rg13.sh D12bn_4_hold_void D13bbn_4_hold_void $M $O V13=ALL
TMO=188 ./rg13.sh D12bn_4_nohold_i64lit D13bbn_4_nohold_i64lit $M $O V13=ALL
TMO=234 ./rg13.sh D12bn_4_nohold_lit D13bbn_4_nohold_lit $M $O V13=ALL
TMO=188 ./rg13.sh D12bn_4_nohold_witok D13bbn_4_nohold_witok $M $O V13=ALL
TMO=221 ./rg13.sh D12bn_4_pi_disp_held D13bbn_4_pi_disp_held $M $O V13=ALL
TMO=188 ./rg13.sh D12bn_6_alive_relaxed D13bbn_6_alive_relaxed $M $O V13=ALL
TMO=186 ./rg13.sh D12bn_6_noapx_outage D13bbn_6_noapx_outage $M $O V13=ALL
TMO=197 ./rg13.sh D12bn_6_ovh_bound49 D13bbn_6_ovh_bound49 $M $O V13=ALL
TMO=183 ./rg13.sh D12bn_6_varB_ovhF D13bbn_6_varB_ovhF $M $O V13=ALL
TMO=328 ./rg13.sh D12bn_7_v10text_devreach D13bbn_7_v10text_devreach $M $O V13=ALL
TMO=232 ./rg13.sh D12bn_7_v9order_e79_isolated D13bbn_7_v9order_e79_isolated $M $O V13=ALL
TMO=188 ./rg13.sh D12bn_9_dead_now D13bbn_9_dead_now $M $O V13=ALL
TMO=189 ./rg13.sh D12bn_9_dead_now_safe D13bbn_9_dead_now_safe $M $O V13=ALL
TMO=189 ./rg13.sh D12bn_9_nodead_fixedrec D13bbn_9_nodead_fixedrec $M $O V13=ALL
TMO=186 ./rg13.sh D12bp_6_apx51_reachable D13bbp_6_apx51_reachable $M $O V13=ALL
TMO=184 ./rg13.sh D12n_4b_noauth_forged_held D13bn_4b_noauth_forged_held $M $O V13=ALL
