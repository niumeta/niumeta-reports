#!/bin/bash
# C.1 #10 (b): V12 = ALL on the round-9 C.1 #1 / #6 / #7 / #9 runs, the A-group representatives D11a_* and every round-9
# negative control D11n_* / D11an_* (replayed verbatim, only V12 changed); C.2 #16: D11_13_d212_* and their negatives.
cd "$(dirname "$0")/.."; export TMO=1800
M=CoreV12D1Auth; O=CoreV11D1Auth
R() { ./rg12.sh "$1" "D12b${1#D11}" $M $O V12=ALL; }
for r in $(cd ../v11/runs && ls -d D11n_* D11an_* D11p_6_apx51_reachable); do R $r; done
for r in D11_13_d212_d2closed_d2cap D11_13_d212_d2open_d2cap D11_13_d212_honest_d2 D11_6_regout_window D11_7_cap129_small_stay D11_4_heldwitness_cap129 \
         D11_6_ovh_cap D11_6_ovh_nocoop D11_6_ovh_coop D11_9_cell_ownrec D11_9_cell_ownrec_cap D11_7b_dev_e7_isolated D11_1_pgen_isolated \
         D11_6_ovh_grad_cap D11_7b_dev_e7 D11_1_pgen_isolated_fn D11_1_pgen_cancel_live D11_7b_dev_e7_fn; do R $r; done
for r in $(cd ../v11/runs && ls -d D11a_* | grep -v e79); do R $r; done
export TMO=2400
R D11_6_ovh_cap_exit
