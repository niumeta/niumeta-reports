#!/bin/bash
# C.1 #6 (a) again for the six pairs of list 10 that ran before the last regeneration of CoreV13D1Auth.tla (guards written as
# boolean values): same names, the last line of a name in results.log is the one that counts.
cd 〈模型目录〉/v13; export TMO=2400
M=CoreV13D1Auth; O=CoreV12D1Auth
for r in D12f_text_prem D12f_13_text D12f_14_ovh_cap D12f_4_hold_forged_small D12f_1_pgen_isolated D12f_3_xhead_veto3_lat1_mono; do
  ./rg13.sh $r D13f${r#D12f} $M $O
done
