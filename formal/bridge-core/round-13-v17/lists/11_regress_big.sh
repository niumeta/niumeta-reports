#!/bin/bash
# Round 13 regression, the larger pairs (same method as list 10)
. 〈模型目录〉/v17/defs17.sh; export TMO=1200
P=""
for r in V16_1_gap_e79 D16_5_d2tgt_e9_t45 V16o_5a_tseff_only_e9 D16_1_fb_sigkeep; do
  ./rg17.sh $r R17_$r $M $O16; P="$P R17_$r=$r"; done
python3 cmp17.py $P > cmp_regress_big.out 2>&1
echo "$(date +%H:%M:%S) NOTE regression (large pairs) CoreV17D1Auth against round 12: $(tail -1 cmp_regress_big.out) (cmp_regress_big.out)" >> results.log
