#!/bin/bash
# TLA-14 C.1 #1: V17_3_l4_witbreak_e7 to exhaustion.  CoreV17D1Auth, the .cfg of round 13 unchanged (R12-L4 + witness chain may
# break, constant 7-day epochs to day 126, V17 = {piob}); single-run limit 5 400 s.  Compared with round 12 (V16_3_l4_witbreak_e7).
. 〈模型目录〉/v19/defs19.sh
TMO=5400 TMOCAP=5400 X VWJ V17_3_l4_witbreak_e7 InvPiNotDisplaced,InvFbNotPastHead,TrackBrakeGap13,TrackPid $L4 TMAX=126 WitBreak=TRUE
C V17_3_l4_witbreak_e7=V16_3_l4_witbreak_e7
