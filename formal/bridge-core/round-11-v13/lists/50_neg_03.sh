#!/bin/bash
# C.1 #6 (b) negatives / probes of TLA-9 / TLA-10 under V13 = ALL, part 3
cd 〈模型目录〉/v13
M=CoreV13D1Auth; O=CoreV12D1Auth
TMO=344 ./rg13.sh D12bn_1_recHash_cancel_live D13bbn_1_recHash_cancel_live $M $O V13=ALL
TMO=220 ./rg13.sh D12bn_1_recHash_deadsafe D13bbn_1_recHash_deadsafe $M $O V13=ALL
TMO=183 ./rg13.sh D12bn_2b_ep_strict_le_tight D13bbn_2b_ep_strict_le_tight $M $O V13=ALL
TMO=183 ./rg13.sh D12bn_2b_ep_strict_lt_tight D13bbn_2b_ep_strict_lt_tight $M $O V13=ALL
TMO=232 ./rg13.sh D12bn_2_nopii2_devreach D13bbn_2_nopii2_devreach $M $O V13=ALL
TMO=714 ./rg13.sh D12bn_2_nopii2_never D13bbn_2_nopii2_never $M $O V13=ALL
TMO=183 ./rg13.sh D12bn_2_notime_lead D13bbn_2_notime_lead $M $O V13=ALL
TMO=184 ./rg13.sh D12bn_2_rev_lead D13bbn_2_rev_lead $M $O V13=ALL
TMO=184 ./rg13.sh D12bn_3_anysig_fallback D13bbn_3_anysig_fallback $M $O V13=ALL
TMO=183 ./rg13.sh D12bn_3_nod2x_not_the_signed_record D13bbn_3_nod2x_not_the_signed_record $M $O V13=ALL
TMO=186 ./rg13.sh D12bn_3_noxhead_pick_oldest D13bbn_3_noxhead_pick_oldest $M $O V13=ALL
