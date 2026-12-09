#!/bin/bash
# C.1 #6 (a), the large pairs (V13 = {}): the round-10 runs with the most states that were made on the final module
cd 〈模型目录〉/v13; export TMO=3000
M=CoreV13D1Auth; O=CoreV12D1Auth
for r in D12_8b_pii_then_piii D12b_6_ovh_cap_exit; do
  ./rg13.sh $r D13g${r#D12} $M $O
done
