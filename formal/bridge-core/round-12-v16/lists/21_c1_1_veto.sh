#!/bin/bash
# C.1 #1, addendum: the "voided veto keeps the cell" branch under the v16 text (TLA-11 D13_2_gap_veto1_track: 46 d at constant
# 7-day epochs, 1.48e8 states in full) under the VIEW, constant 7-day epochs and {7, 9}.
. 〈模型目录〉/v16/defs16.sh; export TMO=2400
X VWJ V16o_1_veto1_e7 InvPiNotDisplaced,InvFbNotPastHead,TrackBrakeGap13,TrackPid $G4 TMAX=140 VK=1
X VWJ V16o_1_veto1_e79 InvPiNotDisplaced,InvFbNotPastHead,TrackBrakeGap13,TrackPid $G4 TMAX=105 "$E79" VK=1
