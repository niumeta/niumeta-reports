#!/bin/bash
# C.1 #10 (a) once more on the FINAL CoreV12D1Auth.tla (the module was regenerated four times during the round: d2_final
# fallback, ESEQ prefix, NoDispPi, agedR - each active only under its own switch / V12 # {}).  V12 = {} and neutral constants.
cd "$(dirname "$0")/.."; export TMO=2400
for r in D11r_text_prem D11y_13_text D11y_14_ovh_cap D11_4_hold_forged_small D11_1_pgen_isolated D11_3_xhead_veto3_lat1_mono D11_7b_dev_e7 D11_9_pii_then_piii; do
  n=${r#D11}; n=${n#[ry]}; ./rg12.sh $r D12f$n CoreV12D1Auth CoreV11D1Auth
done
