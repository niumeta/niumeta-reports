#!/bin/bash
# TLA-14 C.2 #3c: the second gate in the slot update itself, 10.4 (2) v19 (alpha) f.reg = marker.reg and (beta) ts_E(N) > marker.ten,
# with the source check at admission OMITTED (Mode "anysrc").  CoreV19Hold: both on by default; "no_beta" = alpha only (round-13
# "slot_src"); "no_alpha" = beta only.
cd 〈模型目录〉/v19; export TMO=${TMO:-2400}
H() { ./hold19.sh "$@"; }
I8=InvHeldNotSpent,InvUnlockNeedsCover,InvUnlockAfterSwap,InvForgedContained,InvNoOrphanShare,InvExitIncludesHeld,InvExitNoForged,InvUnlockContinues
IK=InvCoverAfterNewFact,InvCoverAfterSeenSwap; IV=InvMarkSync,InvSlotTenure
Q='OPS=0 FDEB=0 ExitOn=FALSE StallOn=FALSE'
# ---- negative controls (must be found)
H H19n_gate_none_rogue InvUnlockNeedsCover "" HMAX=4 OldPost=FALSE 'Mode={"anysrc", "no_alpha", "no_beta"}'
H H19n_gate_alpha_oldpost InvUnlockNeedsCover "" HMAX=4 EMAX=2 $Q Rogue=FALSE 'Mode={"anysrc", "no_beta"}'
H H19n_gate_alpha_prepost InvUnlockNeedsCover "" HMAX=4 EMAX=1 $Q Rogue=FALSE OldPost=FALSE PrePost=TRUE 'Mode={"anysrc", "no_beta"}'
H H19n_gate_alpha_edge InvUnlockNeedsCover "" HMAX=4 EMAX=1 $Q Rogue=FALSE OldPost=FALSE EdgeOn=TRUE 'Mode={"anysrc", "no_beta"}'
H H19n_gate_alpha_edge_hot InvUnlockNeedsCover "" HMAX=4 EMAX=1 $Q Rogue=FALSE OldPost=FALSE EdgeOn=TRUE HotOn=TRUE 'Mode={"anysrc", "no_beta"}'
H H19n_gate_beta_rogue InvUnlockNeedsCover "" HMAX=4 EMAX=1 $Q OldPost=FALSE 'Mode={"anysrc", "no_alpha"}'
# ---- positive controls: alpha + beta, no source check at admission, every adversarial emitter (X, old-tenure A, pre-install B,
# install-block event), ABA + hot-only, ForceQueue import; one shard with / without user ops, two shards
H H19_gate_ab_q TypeOK,$I8,$IK,$IV "" HMAX=4 EMAX=2 $Q PrePost=TRUE EdgeOn=TRUE NFQ=1 HotOn=TRUE 'Mode={"anysrc"}'
H H19_gate_ab_rogue TypeOK,$I8 "" HMAX=4 OldPost=FALSE 'Mode={"anysrc"}'
H H19_gate_ab_q_e1_2s TypeOK,$I8,$IK,$IV "" HMAX=4 EMAX=1 $Q PrePost=TRUE EdgeOn=TRUE NFQ=1 HotOn=TRUE NS=2 'Mode={"anysrc"}'
H H19_gate_ab_full TypeOK,$I8,$IK,$IV "" HMAX=4 EMAX=2 PrePost=TRUE EdgeOn=TRUE 'Mode={"anysrc"}'
