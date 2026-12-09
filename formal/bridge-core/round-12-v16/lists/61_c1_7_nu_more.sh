#!/bin/bash
# C.1 #7, addendum: the measured execution days as bounds (every path executes by then); the combined configuration with one
# captured veto (N16_all with VK = 2 did not finish in 600 s).
cd 〈模型目录〉/v16; export TMO=900
PD() { echo "PDone == now >= $1 => done"; }
MCEXTRA="$(PD 28)" ./nu16.sh N16_c_veto1_lat1_done TypeOK,PDone "" HK=3 VK=1 VLAT=1 TMAX=160
MCEXTRA="$(PD 27)" ./nu16.sh N16n_c_veto1_lat1_done26 TypeOK,PDone "" HK=3 VK=1 VLAT=1 TMAX=160
MCEXTRA="$(PD 50)" ./nu16.sh N16_c_veto1_lat4_done TypeOK,PDone "" HK=3 VK=1 VLAT=4 TMAX=160
MCEXTRA="$(PD 49)" ./nu16.sh N16n_c_veto1_lat4_done48 TypeOK,PDone "" HK=3 VK=1 VLAT=4 TMAX=160
MCEXTRA="$(PD 76)" ./nu16.sh N16_c_veto2_lat4_done TypeOK,PDone "" HK=3 VK=2 VLAT=4 TMAX=160
MCEXTRA="$(PD 24)" ./nu16.sh N16_b_pi_done TypeOK,PDone "" HK=3
MCEXTRA="$(PD 23)" ./nu16.sh N16n_b_pi_done22 TypeOK,PDone "" HK=3
MCEXTRA="$(PD 200)" ./nu16.sh N16_all_vk1 TypeOK,InvNuRoom,InvNoStaleApproval,InvNoBadExec,InvPiBumpOnce,InvPiNotVetoable,InvNearNotExec,InvNoRevert,TrackNu "" HK=3 VK=1 VLAT=4 TMAX=120 AdvOp=TRUE NearOp=TRUE
MCEXTRA="$(PD 200)" ./nu16.sh N16_all_vk1_hk2 TypeOK,InvNuRoom,InvNoStaleApproval,InvNoBadExec,InvPiBumpOnce,InvPiNotVetoable,InvNearNotExec,InvNoRevert,TrackNu "" HK=2 VK=1 VLAT=4 TMAX=120 AdvOp=TRUE NearOp=TRUE
# ADD (addNonce): the same automaton without a P-i
./nu16.sh N16_add TypeOK,InvNuRoom,InvNoStaleApproval,InvNoBadExec,InvNoRevert,TrackNu "" HK=2 Aged=FALSE AdvPi=FALSE AdvOp=TRUE VK=1 VLAT=4
./nu16.sh N16n_add_nonu TypeOK,InvNoStaleApproval "" HK=2 Aged=FALSE AdvPi=FALSE AdvOp=TRUE 'Mode={"nonu"}'
