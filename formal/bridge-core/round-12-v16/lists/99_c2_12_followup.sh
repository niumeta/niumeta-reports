#!/bin/bash
# C.2 #12, follow-up of D16_12_xhead_veto3_lat1_mono_ns (InvRecoverReachVeto violated under the v16 text).  The replayed
# TLA-10 configuration has PiUrg = FALSE (nobody is obliged to propose the P-i) and WitBreak = TRUE.  Trace: the 129 record
# appears on day 28 (t0); the chain is aged, the matured read is usable - nodisp2 keeps the honest side from signing a
# P-iii - and nobody proposes the P-i: nothing happens for 25 days.  => under nodisp2 the recovery of an aged chain depends
# on SOMEBODY proposing the P-i (N12-3).  Runs: the same replay with / without PiUrg, witness chain intact / breakable;
# and the A-group configuration with an intact witness chain, PiUrg off, under the v16 text and under the v13 text.
. 〈模型目录〉/v16/defs16.sh; export TMO=1500
R=D12o_5_xhead_veto3_lat1_mono_ns
./rg16.sh $R D16n_12_veto3_nopiurg_witok $M $O12 V13=ALL V14=ALL WitBreak=FALSE
./rg16.sh $R D16_12_veto3_piurg_witok $M $O12 V13=ALL V14=ALL WitBreak=FALSE PiUrg=TRUE
MCADD='PX44v == t0 >= 0 => now <= t0 + 44 + (VK - vleft) * (3 + VLAT)' ./rg16.sh $R D16_12_veto3_piurg_wide $M $O12 V13=ALL V14=ALL PiUrg=TRUE INV=TypeOK,PX44v,TrackRec
A='SunH=14 SunE=14 V10=ALL T0Stay=TRUE'
X VWT V16n_n3_nopiurg_witok_pb24 PB24 $A PiUrg=FALSE TMAX=112
X VWT V16o_n3_nopiurg_witok_track TrackRec,InvPiNotDisplaced $A PiUrg=FALSE TMAX=112
TEXT=13 X VWT V16o_n3_nopiurg_witok_v13text PB24,TrackRec $A PiUrg=FALSE TMAX=112 'V14={"trk"}'
X VWT V16_n3_piurg_witok_pb24 PB24,TrackRec $A PiUrg=TRUE TMAX=112
