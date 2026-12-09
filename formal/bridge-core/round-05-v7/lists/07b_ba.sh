#!/bin/bash
# re-issue of lists/07_ba.sh (every run of it failed at start-up: negative constant in the cfg, a premature "*)" in the module header)
# C.3 #13 #16 #17, C.4 #25 (registry side of the synthesis), C.5 #28, probe P-3: CoreV7BA (one day per step)
cd "$(dirname "$0")/.."; export FORCE=1 TMO=900
V6="D2Fence=0 ExitRule=v6 KK=0 CapG=FALSE"
# ---- regression: v6 switches must give the round-4 state counts (B6_ttl 3 584, B13_fences_wl0 718 distinct states) ----
./ba.sh R7_B6_ttl InvConsumeWitnessed,InvBASetsFromWitnessed,InvUnbondM,InvUnbond,InvUnbondT $V6 HaltMax=45 WLag=2
./ba.sh R7_B13_fences_wl0 InvConsumeWitnessed,InvBAStall $V6 HaltMax=40
# ---- C.3 #16 InvAnchorAge ----
./ba.sh B7n_nod2_nottl_wl4 InvAnchorAge $V6 TTL=0 HaltMax=30 WLag=4
./ba.sh B7n_nod2_nottl_forge InvAnchorAge $V6 TTL=0 Forge=1 HaltMax=45
A="ExitRule=v6 KK=0 CapG=FALSE"
./ba.sh B7_d2_nottl_wl4 InvAnchorAge,InvUnbondM,InvUnbond,InvUnbondT,InvConsumeWitnessed $A TTL=0 HaltMax=30 WLag=4
./ba.sh B7_d2_nottl_forge InvAnchorAge,InvUnbondM,InvUnbond,InvConsumeWitnessed $A TTL=0 Forge=1 HaltMax=45
./ba.sh B7_d2_ttl_wl4 InvAnchorAge,InvUnbondM,InvUnbond,InvUnbondT,InvConsumeWitnessed $A HaltMax=45 WLag=4
./ba.sh B7_d2_ttl_forge2 InvAnchorAge,InvUnbondM,InvUnbond,InvConsumeWitnessed,InvBASetsFromWitnessed $A Forge=2 HaltMax=45
./ba.sh B7_d2_matured_nottl_wl4 InvAnchorAge,InvUnbondM,InvUnbond $A TTL=0 TauBase=matured HaltMax=30 WLag=4
# recoverable window with / without (d2), witness 0 / 1 / 2 / 4 days late; "strict order" control
for wl in 0 1 2 4; do
  ./ba.sh B7_fences_d2_wl$wl InvConsumeWitnessed,InvBAStall $A HaltMax=40 WLag=$wl
  ./ba.sh B7_fences_nod2_wl$wl InvConsumeWitnessed,InvBAStall $V6 HaltMax=40 WLag=$wl
done
./ba.sh B7n_strict_wl2 InvRecover $A HaltMax=40 WLag=2 Strict=TRUE RecMax=22
./ba.sh B7_skip_wl2 InvRecover $A HaltMax=40 WLag=2 RecMax=22
./ba.sh B7n_strict_wl4 InvRecover $A HaltMax=40 WLag=4 Strict=TRUE RecMax=22
./ba.sh B7_skip_wl4 InvRecover $A HaltMax=40 WLag=4 RecMax=22
# ---- C.3 #13 / #17: persistent blocking, pool composition changes on day 10, re-pin ----
B="$A Lucky=99 NoRelent=TRUE PoolFix=10"
./ba.sh B7n_autoinst InvNoAutoRecover $B AutoInst=TRUE
./ba.sh B7n_repinfree InvBASetsFromWitnessed $B Repin=free
./ba.sh B7n_v6swap InvInheritLive $B Swap=live
./ba.sh B7n_v6swap_exit InvNoExit $B Swap=live
./ba.sh B7_norepin InvNoAutoRecover,InvConsumeWitnessed,InvBASetsFromWitnessed,InvBAStall $B
./ba.sh B7_repin InvNoAutoRecover,InvConsumeWitnessed,InvBASetsFromWitnessed,InvBAStall,InvAnchorAge $B Repin=on
./ba.sh B7_repin_lag9 InvNoAutoRecover,InvConsumeWitnessed,InvBASetsFromWitnessed,InvBAStall,InvAnchorAge $B Repin=on RpLag=9
./ba.sh B7p_repin_recovers ProbeNoRepinMat $B Repin=on
./ba.sh B7_repin_sameblockers InvNoAutoRecover,InvBAStall $A Lucky=99 NoRelent=TRUE Repin=on
./ba.sh B7p_repin_sameblockers ProbeNoRepinMat $A Lucky=99 NoRelent=TRUE Repin=on
# C.5 #28 / P-3: the pool is fine again from day 1, the installed set keeps blocking; re-pin proposed on stall day RpAt
for at in 1 10 20 24 25 26 27 28 29 30; do
  ./ba.sh B7_repin_at$at InvNoExit,InvNoAutoRecover,InvAnchorAge $A Lucky=99 NoRelent=TRUE PoolFix=1 Repin=on RpAt=$at
done
./ba.sh B7_repin_at20_lag9 InvNoExit $A Lucky=99 NoRelent=TRUE PoolFix=1 Repin=on RpAt=20 RpLag=9
# ---- C.4 #25: composed model (open latch 7-of-10, first-deposit rule, (d2), (g), set validity, fences, halt) ----
S=InvConsumeWitnessed,InvBASetsFromWitnessed,InvBAStall,InvUnbond,InvUnbondT,InvUnbondM,InvAnchorAge,InvLatch,InvNoPreOpenExit,InvNoOneWay,InvBootPerCkpt
./ba.sh S7n_v6exit_blocked InvNoPreOpenExit ExitRule=v6 Lucky=99 NoRelent=TRUE
./ba.sh S7n_nocapg InvBootPerCkpt KeysLost=TRUE Forge=1 CapG=FALSE
./ba.sh S7p_open ProbeNoOpen
./ba.sh S7p_deposit ProbeNoDeposit
./ba.sh S7p_keyslost_pay InvConsumeWitnessed KeysLost=TRUE Forge=1
./ba.sh S7_base $S
./ba.sh S7_halt45_wl2 $S HaltMax=45 WLag=2
./ba.sh S7_blocked_never $S,InvNoExit,ProbeNoDeposit Lucky=99 NoRelent=TRUE
./ba.sh S7_lucky3_tb2 $S Lucky=3 TBud=2 TRun=2
./ba.sh S7_forge1_halt20 $S Forge=1 HaltMax=20
./ba.sh S7_keyslost_forge1 InvBootPerCkpt,InvBAStall,InvNoPreOpenExit,InvNoOneWay,InvAnchorAge KeysLost=TRUE Forge=1
./ba.sh S7_repin $S,InvNoAutoRecover Lucky=99 NoRelent=TRUE PoolFix=10 Repin=on
export TMO=1500
./ba.sh S7_halt45_wl2_lucky2 $S HaltMax=45 WLag=2 Lucky=2
./ba.sh S7_forge2_halt30 $S Forge=2 HaltMax=30
echo "$(date +%H:%M:%S) NOTE lists/07b_ba.sh finished" >> results.log
