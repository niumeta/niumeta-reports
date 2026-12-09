#!/bin/bash
# (list 21 re-cut: runs from H19o_clear_own_readcmp on; the runs before it are in list 21)
# TLA-14 C.2 #3: the tenure slot of 10.4 (2) v19 on CoreV19Hold - marker written with the cursor by all three kinds of import
# (deposit, coverage fact, ForceQueue entry: NFQ = 1), two shards (NS = 2), hot-only executeHot (HotOn), lazy implementation.
# Names: H19_ positive, ..n_ negative control (must be found), ..o_ observation, ..p_ probe (violated = reachable), ..c_ side check.
cd 〈模型目录〉/v19; export TMO=${TMO:-2400}
H() { ./hold19.sh "$@"; }
I8=InvHeldNotSpent,InvUnlockNeedsCover,InvUnlockAfterSwap,InvForgedContained,InvNoOrphanShare,InvExitIncludesHeld,InvExitNoForged,InvUnlockContinues
I6=InvHeldNotSpent,InvForgedContained,InvNoOrphanShare,InvExitIncludesHeld,InvExitNoForged,InvUnlockContinues   # the six that do not depend on the premise of 10.4 (3)
IK=InvCoverAfterNewFact,InvCoverAfterSeenSwap; IV=InvMarkSync,InvSlotTenure
Q='OPS=0 FDEB=0 ExitOn=FALSE StallOn=FALSE'; AD='ADef=TRUE Rogue=FALSE OldPost=FALSE'
V19='NFQ=1 HotOn=TRUE PrePost=TRUE EdgeOn=TRUE'
# (5) clearing after the unlock of the same block
H H19n_clear_late InvCoverAfterSeenSwap "" HMAX=4 EMAX=1 $Q $AD 'Mode={"clear_late"}'
# (6) the strict > of the emission bound (pinned in v19): >= at admission with / without (beta) behind it
H H19n_edge_ge_nobeta InvUnlockNeedsCover "" HMAX=4 EMAX=1 $Q Rogue=FALSE OldPost=FALSE EdgeOn=TRUE 'Mode={"tstart_ge", "no_beta"}'
H H19c_edge_ge_beta TypeOK,$I8 "" HMAX=4 EMAX=2 $Q Rogue=FALSE OldPost=FALSE EdgeOn=TRUE HotOn=TRUE 'Mode={"tstart_ge"}'
# (7) no cursor
H H19n_nocursor InvCoverAfterSeenSwap,InvCoverAfterNewFact "" HMAX=4 EMAX=1 $Q $AD 'Mode={"nocursor"}'
# ---- probes: genuine unlocks stay reachable under the marker of a later tenure (swap, ABA, hot-only), in both shards; a
# ForceQueue import alone clears
G='Mode={"gprobe"}'
H H19p_good_unlock_t1 ProbeNoGoodUnlockT1 "" HMAX=4 EMAX=1 $Q Rogue=FALSE OldPost=FALSE "$G"
H H19p_good_unlock_aba ProbeNoGoodUnlockABA "" HMAX=4 EMAX=2 $Q Rogue=FALSE OldPost=FALSE "$G"
H H19p_good_unlock_hot ProbeNoGoodUnlockHot "" HMAX=4 EMAX=1 $Q Rogue=FALSE OldPost=FALSE HotOn=TRUE "$G"
H H19p_good_unlock_t2_2s ProbeNoGoodUnlockT2 "" HMAX=4 EMAX=2 $Q Rogue=FALSE OldPost=FALSE HotOn=TRUE NS=2 "$G"
H H19p_two_unlocks_2s ProbeNoTwoUnlocks "" HMAX=4 EMAX=1 $Q Rogue=FALSE OldPost=FALSE NS=2
H H19p_fq_clear ProbeNoFqClear "" HMAX=4 EMAX=1 $Q Rogue=FALSE OldPost=FALSE NFQ=1
C() { python3 cmp19.py "$@" | while read -r l; do echo "$(date +%H:%M:%S) NOTE cmp $l" >> results.log; done; }
# ---- positive controls, ONE shard.  Outside the premise (A defective in its first tenure), ABA + hot-only, ForceQueue import;
# inside the premise with every adversarial emitter.  Lazy implementation: "dual" (InvLazyEq) and "lazy" under ViewLazy (same count)
H H19_adef_aba_1s TypeOK,$IK,$IV,$I6 "" HMAX=4 EMAX=2 $Q $AD $V19
H H19_dual_adef_aba_1s InvLazyEq,$IK "" HMAX=4 EMAX=2 $Q $AD $V19 'Mode={"dual"}'
CFGEXTRA='VIEW ViewLazy' H H19_lazyview_adef_aba_1s TypeOK,$IK,$I6 "" HMAX=4 EMAX=2 $Q $AD $V19 'Mode={"lazy"}'
H H19o_lazy_noview_adef_aba_1s TypeOK,$IK,$I6 "" HMAX=4 EMAX=2 $Q $AD $V19 'Mode={"lazy"}'
H H19_text_q_1s TypeOK,$I8,$IK,$IV "" HMAX=4 EMAX=2 $Q $V19
CFGEXTRA='VIEW ViewLazy' H H19_lazyview_text_q_1s TypeOK,$I8,$IK "" HMAX=4 EMAX=2 $Q $V19 'Mode={"lazy"}'
C H19_lazyview_adef_aba_1s=H19_adef_aba_1s H19_lazyview_text_q_1s=H19_text_q_1s H19c_clear_own_1s=H19r_tenure_adef_swap1
# ---- TWO shards at block height 3 (HMAX = 4 with two shards is 1e8+ states per run; those are in list 21c).  The negative controls
# are found at the same height, so the configuration reaches the mutations.
T3='HMAX=3 NS=2 NFQ=1 HotOn=TRUE'
H H19n_clear_own_2s_h3 InvCoverAfterSeenSwap "" $T3 EMAX=1 $Q $AD 'Mode={"clear_own"}'
H H19n_v18slot_2s_h3 $IK "" $T3 EMAX=2 $Q $AD 'Mode={"v18slot"}'
H H19n_clear_late_2s_h3 InvCoverAfterSeenSwap "" $T3 EMAX=1 $Q $AD 'Mode={"clear_late"}'
H H19p_good_unlock_t1_2s_h3 ProbeNoGoodUnlockT1 "" $T3 EMAX=1 $Q Rogue=FALSE OldPost=FALSE "$G"
H H19_adef_e1_2s_h3 TypeOK,$IK,$IV,$I6 "" $T3 EMAX=1 $Q $AD PrePost=TRUE EdgeOn=TRUE
H H19_dual_adef_e1_2s_h3 InvLazyEq,$IK "" $T3 EMAX=1 $Q $AD PrePost=TRUE EdgeOn=TRUE 'Mode={"dual"}'
CFGEXTRA='VIEW ViewLazy' H H19_lazyview_adef_e1_2s_h3 TypeOK,$IK,$I6 "" $T3 EMAX=1 $Q $AD PrePost=TRUE EdgeOn=TRUE 'Mode={"lazy"}'
H H19o_clear_own_readcmp_2s_h3 $IK "" $T3 EMAX=1 $Q $AD 'Mode={"clear_own", "readcmp"}'
H H19_adef_aba_2s_h3 TypeOK,$IK,$IV,$I6 "" $T3 EMAX=2 $Q $AD PrePost=TRUE EdgeOn=TRUE
H H19_text_q_aba_2s_h3 TypeOK,$I8,$IK,$IV "" $T3 EMAX=2 $Q PrePost=TRUE EdgeOn=TRUE
C H19_lazyview_adef_e1_2s_h3=H19_adef_e1_2s_h3
