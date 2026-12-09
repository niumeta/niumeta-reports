#!/bin/bash
# C.4: the round-9 bounded D1 runs with real epoch length {7, 9} / {7, 8, 9} (non-isolated), V12 = ALL, long limit
cd "$(dirname "$0")/.."; export TMO=3600
M=CoreV12D1Auth; O=CoreV11D1Auth
./rg12.sh D11a_1_stay_e79 D12b_a_1_stay_e79 $M $O V12=ALL
./rg12.sh D11a_13_text_e79 D12c_a13_text_e79 $M $O V12=ALL
./rg12.sh D11_7b_dev_e79 D12c_7b_dev_e79 $M $O V12=ALL
./rg12.sh D11_7_dev_e789 D12c_7_dev_e789 $M $O V12=ALL
