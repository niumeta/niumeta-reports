#!/bin/bash
# Regression, addendum.  R16e_fbwait_as_v14 (V14 = {"fbwait"}, full graph) has 280 152 states against 275 155 of the round-11
# candidate run D13c_3_fbwait (C13 = {"fbwait"}): with V14 # {} the round-12 ghost `pis` is alive (it is off with V14 = {}).
# The same run under a VIEW that hides ONLY pis must give the round-11 number.
cd 〈模型目录〉/v16; export TMO=600
MCADD='VNoPis == <<v11vars, g12, g13, sp, backs, nbk, rmb, rmT, rmAged>>' CFGEXTRA='VIEW VNoPis' ./rg16.sh D13c_3_fbwait R16e_fbwait_as_v14_nopis CoreV16D1Auth CoreV13D1Auth 'C13={}' 'V14={"fbwait"}'
echo "$(date +%H:%M:%S) NOTE $(python3 cmp16.py R16e_fbwait_as_v14_nopis=D13c_3_fbwait | head -1 | tr -s ' ')" >> results.log
