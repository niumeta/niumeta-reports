#!/bin/bash
# I-64 v13 table (23 + k (3 + void latency)) under the v13 text.  The TLA-10 runs D12_5_xhead_(veto k lat l)_mono are
# round-9 configurations with WitBreak = TRUE; under V13 = ALL they stop at PB23 at once (a P-i proposed first, the matured
# read failing the next day, the P-iii one day late: the documented price of rule (d), wide bound 44 d).  The table is a
# statement for an intact witness chain: the same seven configurations with WitBreak = FALSE.
cd 〈模型目录〉/v13; export TMO=900
M=CoreV13D1Auth; O=CoreV12D1Auth
./rg13.sh D12_5_xhead_mono D13w_5_xhead_mono $M $O V13=ALL WitBreak=FALSE
for k in 1 2 3; do for l in 0 1; do ./rg13.sh D12_5_xhead_veto${k}_lat${l}_mono D13w_5_xhead_veto${k}_lat${l}_mono $M $O V13=ALL WitBreak=FALSE; done; done
./rg13.sh D12_5b_plat1 D13w_5b_plat1 $M $O V13=ALL WitBreak=FALSE
./rg13.sh D12_4d_hold_stay_23d D13w_4d_hold_stay_23d $M $O V13=ALL WitBreak=FALSE
./rg13.sh D12_5_stay_e7 D13w_5_stay_e7 $M $O V13=ALL WitBreak=FALSE
