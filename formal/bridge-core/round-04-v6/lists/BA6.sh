#!/bin/bash
# C.3 (feature 248, v6): registry-side model CoreV6BA.  BOUNDED / SMALL model (one shard, one-day steps).
cd "$(dirname "$0")/.."
SAFE=InvConsumeWitnessed,InvBASetsFromWitnessed
export TMO=${TMO:-420}
# #1 / #3 / #4  forgery (both proof systems broken), adversary below T(n) in every real set
./ba6.sh B1_forge2 $SAFE,InvBAStall Forge=2
./ba6.sh B1_forge1_lucky1 $SAFE,InvBAStall Forge=1 Lucky=1
./ba6.sh B1_forge1_halt6_tb1 $SAFE,InvBAStall Forge=1 HaltMax=6 TBud=1 TRun=1
./ba6.sh B1_forge1_halt40 $SAFE,InvBAStall,InvUnbondM,InvUnbond,InvUnbondT Forge=1 HaltMax=40
./ba6.sh B1n_cover InvConsumeWitnessed Forge=1 Mat=cover
./ba6.sh B4n_nowit InvConsumeWitnessed Forge=1 Mat=none
./ba6.sh B3n_coversets InvBASetsFromWitnessed Forge=1 Mat=cover SetUpd=cover
./ba6.sh B3_direct_coversets $SAFE Forge=2 Mat=direct SetUpd=cover
# #5  persistent blocking: no freeze without exit; exit reachable
./ba6.sh B5_block InvBAStall Lucky=99
./ba6.sh B5x_block_exit InvNoExit Lucky=99
./ba6.sh B5_block_halt InvBAStall Lucky=99 HaltMax=10
./ba6.sh B5n_alive3 InvBAStall Lucky=99 Alive3BA=TRUE
./ba6.sh B5_rec_halt20 InvRecover,InvBAStall HaltMax=20 RecMax=20
./ba6.sh B5n_wincap3 InvRecover HaltMax=20 RecMax=20 WinCap=3 TTL=0
# #6  set TTL: the anchor is never older than the unbonding period when something matures
./ba6.sh B6_ttl InvUnbondM,InvBAStall HaltMax=45 WLag=2
./ba6.sh B6_ttl_forge InvUnbondM,InvBAStall HaltMax=45 Forge=1
./ba6.sh B6n_nottl InvUnbondM HaltMax=45 WLag=2 TTL=0
./ba6.sh B6n_nottl_forge InvUnbondM HaltMax=45 Forge=1 TTL=0
./ba6.sh B6_ttl_nomatfence InvUnbondM HaltMax=45 WLag=2 MatFence=0
./ba6.sh B6_ttl_nomatfence_forge InvUnbondM HaltMax=45 Forge=1 MatFence=0
./ba6.sh B6_matured_nottl InvUnbondM HaltMax=45 WLag=2 TTL=0 TauBase=matured
./ba6.sh B6_matured_nottl_forge InvUnbondM HaltMax=45 Forge=1 TTL=0 TauBase=matured
# #13  three fences: longest outage after which the shard still recovers (NEWREC), by witness lag
for wl in 0 1 2; do ./ba6.sh B13_fences_wl$wl InvBAStall HaltMax=40 WLag=$wl; done
./ba6.sh B13n_noaccfence InvBAStall HaltMax=40 AccFence=0
./ba6.sh B13n_noaccfence_wl2 InvBAStall HaltMax=40 AccFence=0 WLag=2
./ba6.sh B13_onlyacc InvBAStall HaltMax=40 TTL=0 MatFence=0
./ba6.sh B13_onlyacc_wl2 InvBAStall HaltMax=40 TTL=0 MatFence=0 WLag=2
./ba6.sh B13_fences_matured InvBAStall HaltMax=40 TauBase=matured
./ba6.sh B13_fences_matured_wl2 InvBAStall HaltMax=40 TauBase=matured WLag=2
# #14  registry swap: inheritBA reads the live values at executeHot (execution up to 30 d after the time lock)
./ba6.sh B14_live $SAFE,InvInheritLive Swap=live ExecLag=30
./ba6.sh B14_live_lucky $SAFE,InvBAStall Swap=live ExecLag=30 Lucky=1
./ba6.sh B14n_deploy InvInheritLive Swap=deploy ExecLag=30
./ba6.sh B14n_deploy_lag0 InvInheritLive Swap=deploy ExecLag=0
# #18  latestMatured peak age with 1 / 2 / 3 consecutive un-witnessed windows; N1 = 5 d (negative: 3 d)
./ba6.sh B18_t1 InvN1 TBud=1 TRun=1
./ba6.sh B18_t2 InvN1 TBud=2 TRun=2
./ba6.sh B18_t3 InvN1 TBud=3 TRun=3
./ba6.sh B18n_n1_3 InvN1 TBud=1 TRun=1 N1=3
# #21  fenced-off entries are skipped
./ba6.sh B21_skip InvUnbond,InvLatch,InvBAStall,InvRecover HaltMax=40 WLag=2 RecMax=22
./ba6.sh B21_skip_tb InvUnbond,InvLatch,InvBAStall,InvRecover HaltMax=40 TBud=2 TRun=2 RecMax=22
./ba6.sh B21n_strict InvRecover HaltMax=40 WLag=2 RecMax=22 Strict=TRUE
./ba6.sh B21n_call InvLatch HaltMax=40 FenceAt=call
# #22  tau_base readings
./ba6.sh B22_pv2 InvUnbond,InvUnbondT,InvUnbondM HaltMax=45 Forge=1
./ba6.sh B22_pv2_wl2 InvUnbond,InvUnbondT,InvUnbondM HaltMax=45 WLag=2
./ba6.sh B22_matured InvUnbond,InvUnbondT,InvUnbondM HaltMax=45 Forge=1 TauBase=matured
./ba6.sh B22_matured_wl2 InvUnbond,InvUnbondT,InvUnbondM HaltMax=45 WLag=2 TauBase=matured
./ba6.sh B22n_claimed InvUnbondT HaltMax=45 Forge=1 TauBase=claimed TTL=0
./ba6.sh B22n_claimed_ttl InvUnbondT,InvUnbondM HaltMax=45 Forge=1 TauBase=claimed
./ba6.sh B22_pv2_nottl_T InvUnbondT HaltMax=45 Forge=1 TTL=0
