#!/bin/bash
# Round 13 regression: "v17 switches off (V17 = {}, PIL = 0) = the final round-12 module".  Replays of round-12 runs
# (MC module + .cfg verbatim, incl. V14 with rotmono where the old run had it) on CoreV17D1Auth; distinct / generated states,
# verdict and tracked maxima are compared with ../v16/results.log (cmp17.py -> cmp_regress.out and NOTE lines).
. 〈模型目录〉/v17/defs17.sh; export TMO=900
P=""
for r in D16_1_gap_e7 V16_1_gap_e7 D16_1_l4_e7_t200 V16_5_d2tgt_e9_t45 V16o_5a_out12_30_d2tgt_norm V16o_5a_out12_45_d2tgt D16_4_third_e7 V16_3_a13_witbreak V16o_n3_nopiurg_witok_track D16_12_veto3_piurg_witok D16p_1_regout30 V16n_5_neither_dev V16_5a_live_d2tgt_e79 D16_1_fb_stay_e79_ns D16o_1_xlat2_e7 V16n_n3_nopiurg_witok_pb24 D16n_12_veto3_nopiurg_witok; do
  ./rg17.sh $r R17_$r $M $O16; P="$P R17_$r=$r"; done
python3 cmp17.py $P > cmp_regress.out 2>&1
echo "$(date +%H:%M:%S) NOTE regression CoreV17D1Auth (V17 = {}, PIL = 0) against round 12: $(tail -1 cmp_regress.out) (cmp_regress.out)" >> results.log
