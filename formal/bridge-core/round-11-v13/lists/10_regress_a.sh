#!/bin/bash
# C.1 #6 (a): V13 = {} /\ C13 = {} and the neutral values of the round-11 constants = the FINAL round-10 module
# CoreV12D1Auth.  Each run is a round-10 run replayed verbatim (constants, invariants, MC additions, constraints) on
# CoreV13D1Auth; the number of distinct states must equal the round-10 value (cmp13.py).  Only round-10 runs that were made
# on the final CoreV12D1Auth.tla are used (v12_final_module_runs.txt).  Part 1: V12 = {} (the D12f_* set of R10-4.0);
# part 2: the v12 text (V12 = ALL) with every round-10 feature in use.
cd 〈模型目录〉/v13; export TMO=2400
M=CoreV13D1Auth; O=CoreV12D1Auth
for r in D12f_text_prem D12f_13_text D12f_14_ovh_cap D12f_4_hold_forged_small D12f_1_pgen_isolated D12f_3_xhead_veto3_lat1_mono D12f_7b_dev_e7 D12f_9_pii_then_piii; do
  ./rg13.sh $r D13f${r#D12f} $M $O
done
for r in D12_5_xhead_fallback D12_5_fallback_pc1f D12_5_stay_e79 D12_5_stay_e7 D12_5a_latest_e5_1 D12_5_xhead_veto2_lat1_mono D12_4d_hold_forged_small D12_4d_hold_stay_23d \
         D12_4d_gap_held12 D12o_4d_hold_veto1 D12_9_nostop_t63 D12b_6_ovh_cap D12b_6_regout_window D12b_6_ovh_grad_cap D12c_a13_text_nodisp_track D12_1b_e79_mono_t63; do
  ./rg13.sh $r D13g${r#D12} $M $O
done
