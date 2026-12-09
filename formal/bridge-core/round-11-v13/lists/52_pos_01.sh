#!/bin/bash
# C.1 #6 (b) positives of TLA-10 under V13 = ALL, part 1
cd 〈模型目录〉/v13
M=CoreV13D1Auth; O=CoreV12D1Auth
TMO=204 ./rg13.sh D12_1a_lead_ns_lt_tp1 D13b_1a_lead_ns_lt_tp1 $M $O V13=ALL
TMO=202 ./rg13.sh D12_1a_lead_ns_lt_tp2 D13b_1a_lead_ns_lt_tp2 $M $O V13=ALL
TMO=218 ./rg13.sh D12_1a_lead_ns_lt_tp3 D13b_1a_lead_ns_lt_tp3 $M $O V13=ALL
TMO=192 ./rg13.sh D12_1c_d2tgt_lag0 D13b_1c_d2tgt_lag0 $M $O V13=ALL
TMO=376 ./rg13.sh D12_1c_d2tgt_lag1 D13b_1c_d2tgt_lag1 $M $O V13=ALL
TMO=202 ./rg13.sh D12_1c_d1tgt_d2cap D13b_1c_d1tgt_d2cap $M $O V13=ALL
TMO=432 ./rg13.sh D12_2_ep_strict_lt D13b_2_ep_strict_lt $M $O V13=ALL
TMO=528 ./rg13.sh D12_2_ep_ns_lt D13b_2_ep_ns_lt $M $O V13=ALL
TMO=508 ./rg13.sh D12_2_ep_ns_lt_p2 D13b_2_ep_ns_lt_p2 $M $O V13=ALL
TMO=189 ./rg13.sh D12_3a_d2_e7 D13b_3a_d2_e7 $M $O V13=ALL
TMO=189 ./rg13.sh D12_3a_d2_e9 D13b_3a_d2_e9 $M $O V13=ALL
