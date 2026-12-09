#!/bin/bash
# C.1 #7, addendum 2: baselines without the adversary for every (FL, RS) of the race table; the combined configuration
# without the independent near-MAGIC sub-automaton (N16_all / N16_all_vk1 are products with it).
cd 〈模型目录〉/v16; export TMO=900
for fl in 0 1; do for rs in 0 1 2; do ./nu16.sh N16o_b_base_fl${fl}_rs${rs} TypeOK,TrackNu "" HK=3 FL=$fl RS=$rs AdvPi=FALSE; done; done
I=TypeOK,InvNuRoom,InvNoStaleApproval,InvNoBadExec,InvPiBumpOnce,InvPiNotVetoable,InvNoRevert,TrackNu
./nu16.sh N16_comb_vk1 $I "" HK=3 VK=1 VLAT=4 TMAX=120 AdvOp=TRUE
./nu16.sh N16_comb_vk1_hk2 $I "" HK=2 VK=1 VLAT=4 TMAX=120 AdvOp=TRUE
./nu16.sh N16_comb_vk1_lat1 $I "" HK=3 VK=1 VLAT=1 TMAX=120 AdvOp=TRUE
./nu16.sh N16_near_with_race TypeOK,InvNearNotExec,InvPiBumpOnce,InvNoRevert "" HK=3 NearOp=TRUE
# the configurations with the adversary's own operation again: the honest side now cancels that operation the day it is
# cancellable (it was left in the cell at will before, which inflated NEWDONEAT; no invariant is affected)
./nu16.sh N16_a_stale TypeOK,InvNuRoom,InvNoStaleApproval,InvNoBadExec,TrackNu "" AdvOp=TRUE AdvPi=FALSE Aged=FALSE HK=2
./nu16.sh N16n_a_stale_nonu TypeOK,InvNoStaleApproval "" AdvOp=TRUE AdvPi=FALSE Aged=FALSE HK=2 'Mode={"nonu"}'
./nu16.sh N16o_a_stale_nonu_badexec TypeOK,InvNoBadExec "" AdvOp=TRUE AdvPi=FALSE Aged=FALSE HK=2 'Mode={"nonu"}'
./nu16.sh N16_add TypeOK,InvNuRoom,InvNoStaleApproval,InvNoBadExec,InvNoRevert,TrackNu "" HK=2 Aged=FALSE AdvPi=FALSE AdvOp=TRUE VK=1 VLAT=4
./nu16.sh N16n_add_nonu TypeOK,InvNoStaleApproval "" HK=2 Aged=FALSE AdvPi=FALSE AdvOp=TRUE 'Mode={"nonu"}'
