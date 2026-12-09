#!/bin/bash
# C.1 #7: the nonce nu (S10) with the v16 node rules (CRV-NODE-17 / 18 v16).  Module CoreV16Nu (new this round).
cd 〈模型目录〉/v16; export TMO=600
PD() { echo "PDone == now >= $1 => done"; }
# ---- (a) revoke, then re-propose inside the original deadline
./nu16.sh N16_a_stale TypeOK,InvNuRoom,InvNoStaleApproval,InvNoBadExec "" AdvOp=TRUE AdvPi=FALSE Aged=FALSE HK=2
./nu16.sh N16n_a_stale_nonu TypeOK,InvNoStaleApproval "" AdvOp=TRUE AdvPi=FALSE Aged=FALSE HK=2 'Mode={"nonu"}'
./nu16.sh N16o_a_stale_nonu_badexec TypeOK,InvNoBadExec "" AdvOp=TRUE AdvPi=FALSE Aged=FALSE HK=2 'Mode={"nonu"}'
# ---- (b) v15: the P-i race.  honest P-ii and honest P-iii; final view lag 0 / 1; re-sign latency 0 / 1 / 2
for hk in 2 3; do for fl in 0 1; do for rs in 0 1 2; do
  MCEXTRA="$(PD 60)" ./nu16.sh N16_b_pi_hk${hk}_fl${fl}_rs${rs} TypeOK,InvNuRoom,InvPiBumpOnce,InvPiNotVetoable,InvNoRevert,PDone,TrackNu "" HK=$hk FL=$fl RS=$rs
done; done; done
./nu16.sh N16p_b_pi_reach TypeOK,ProbeNoHExec "" HK=3
# baseline without the adversary (what the race costs)
for hk in 2 3; do ./nu16.sh N16o_b_base_hk${hk} TypeOK,TrackNu "" HK=$hk AdvPi=FALSE; done
# two bumps in one episode must not be reachable; one is
MCEXTRA='PNoBump == bumpTot = 0' ./nu16.sh N16p_b_bump_reach TypeOK,PNoBump "" HK=3
# negative (v15): the P-i does not bump the nonce while the cell reads opNonce - 1 => the P-i is vetoable
./nu16.sh N16n_b_pi_nobump TypeOK,InvPiNotVetoable "" HK=3 VK=1 'Mode={"pi_nobump"}'
# negative (v16): execution co-signature with nu = opNonce (v15 literal) => the P-iii never executes
./nu16.sh N16n_c_xs_lit TypeOK,ProbeNoHExec "" HK=3 'Mode={"xs_lit"}'
./nu16.sh N16n_c_xs_lit_nopi TypeOK,ProbeNoHExec "" HK=3 AdvPi=FALSE 'Mode={"xs_lit"}'
./nu16.sh N16p_c_xs_text TypeOK,ProbeNoHExec "" HK=3 AdvPi=FALSE
# without the re-read of CRV-NODE-18 (iii) stale submissions reach the contract (they revert; nothing else changes)
./nu16.sh N16n_b_noreread TypeOK,InvNoRevert "" HK=3 'Mode={"noreread"}'
MCEXTRA="$(PD 60)" ./nu16.sh N16o_b_noreread_done TypeOK,InvPiBumpOnce,PDone,TrackNu "" HK=3 'Mode={"noreread"}'
# ---- (c) v15 I-2: pre-set vetoes on a future nonce (captured third chain, VK vetoes, voided VLAT days after the cast)
for vk in 1 2 3; do for vl in 1 2 4; do
  MCEXTRA="$(PD 200)" ./nu16.sh N16_c_veto${vk}_lat${vl} TypeOK,InvNuRoom,InvPiBumpOnce,InvPiNotVetoable,InvNoRevert,TrackNu "" HK=3 VK=$vk VLAT=$vl TMAX=160
done; done
MCEXTRA="$(PD 200)" ./nu16.sh N16_c_veto2_lat4_hk2 TypeOK,InvNuRoom,InvPiBumpOnce,InvPiNotVetoable,TrackNu "" HK=2 VK=2 VLAT=4 TMAX=160
MCEXTRA="$(PD 200)" ./nu16.sh N16o_c_veto2_lat4_nopi TypeOK,InvNuRoom,TrackNu "" HK=3 VK=2 VLAT=4 TMAX=160 AdvPi=FALSE
# ---- (d) v16 M-1: vetoes are not subject to the refusal surface
./nu16.sh N16_d_near TypeOK,InvNearNotExec "" NearOp=TRUE HK=2 AdvPi=FALSE Aged=FALSE
./nu16.sh N16n_d_near_refuse TypeOK,InvNearNotExec "" NearOp=TRUE HK=2 AdvPi=FALSE Aged=FALSE 'Mode={"veto_refuse"}'
# everything together
MCEXTRA="$(PD 200)" ./nu16.sh N16_all TypeOK,InvNuRoom,InvNoStaleApproval,InvNoBadExec,InvPiBumpOnce,InvPiNotVetoable,InvNearNotExec,InvNoRevert,TrackNu "" HK=3 VK=2 VLAT=4 TMAX=160 AdvOp=TRUE NearOp=TRUE
