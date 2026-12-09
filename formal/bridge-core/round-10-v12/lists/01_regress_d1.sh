#!/bin/bash
# C.1 #10 (a): V12 = {} and the neutral values of the round-10 constants = the final round-9 module CoreV11D1Auth.
# Every run is the round-9 run of the same name replayed verbatim (constants, invariants, MCEXTRA, constraints) on
# CoreV12D1Auth; the number of distinct states must equal the round-9 value (cmp12.py).  Serial.
cd "$(dirname "$0")/.."; export TMO=2400
R() { ./rg12.sh "$1" "D12r_${1#D11?_}" CoreV12D1Auth CoreV11D1Auth; }
# tool-chain check: the round-9 module itself, again
./rg12.sh D11r_text_prem D12v_text_prem CoreV11D1Auth CoreV11D1Auth
./rg12.sh D11r_text_prem D12r_text_prem CoreV12D1Auth CoreV11D1Auth
./rg12.sh D11y_13_text D12r_y13_text CoreV12D1Auth CoreV11D1Auth
./rg12.sh D11y_14_ovh_cap D12r_y14_ovh_cap CoreV12D1Auth CoreV11D1Auth
for r in D11_4_hold_forged_small D11_1_pgen_isolated D11_3_xhead_veto3_lat1_mono D11_7b_dev_e7 D11_9_pii_then_piii D11_2c_ns_lt_cancel_live D11_6_ovh_cap_exit; do
  ./rg12.sh $r D12r_${r#D11_} CoreV12D1Auth CoreV11D1Auth
done
