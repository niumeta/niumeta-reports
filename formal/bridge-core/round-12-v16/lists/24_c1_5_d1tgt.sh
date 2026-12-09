#!/bin/bash
# C.1 #5, honest D1 target chain: the unrestricted run (any number of regressions, horizon 42) does not finish in 2 400 s;
# adjacent configurations: shorter horizons; at most ONE regression block in a run (NBK = 1) at horizons 42 and 56.
. 〈模型目录〉/v16/defs16.sh; export TMO=1500
X VWF V16_5_d1tgt_e9_t30 $I3 $D1T TsBack=1 "$E9" TMAX=30
X VWF V16_5_d1tgt_e9_nbk1 $I3 $D1T TsBack=1 "$E9" TMAX=42 NBK=1
X VWF V16_5_d1tgt_e79_nbk1 $I3 $D1T TsBack=1 "$E79" TMAX=42 NBK=1
# honest D2 target chain, epoch lengths {7, 9}: adjacent configurations of V16_5_d2tgt_e79_t56
X VWF V16_5_d2tgt_e79_t42 $I3 $D2T TsBack=1 "$E79" TMAX=42
X VWF V16_5_d2tgt_e79_t56_nbk1 $I3 $D2T TsBack=1 "$E79" TMAX=56 NBK=1
