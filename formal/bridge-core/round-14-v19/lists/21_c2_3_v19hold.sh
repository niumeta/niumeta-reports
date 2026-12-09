#!/bin/bash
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
# ---- negative controls first (small).  (1) the v18 single slot re-introduced: both N13-1 counterexamples must come back
H H19n_v18slot_adef_aba_newfact InvCoverAfterNewFact "" HMAX=4 EMAX=2 $Q $AD 'Mode={"v18slot"}'
H H19n_v18slot_adef_swap1 InvCoverAfterSeenSwap "" HMAX=4 EMAX=1 $Q $AD 'Mode={"v18slot"}'
H H19n_v18slot_adef_aba_2s_v19 $IK "" HMAX=4 EMAX=2 $Q $AD $V19 NS=2 'Mode={"v18slot"}'
# (2) marker by address only: one swap is enough for it, ABA is not
H H19c_kreg_adef_swap1 $IK "" HMAX=4 EMAX=1 $Q $AD 'Mode={"kreg"}'
H H19n_kreg_adef_aba $IK "" HMAX=4 EMAX=2 $Q $AD 'Mode={"kreg"}'
H H19o_kreg_adef_hotonly $IK "" HMAX=4 EMAX=1 $Q $AD HotOn=TRUE 'Mode={"kreg"}'
# (3) marker not written together with the cursor by every kind of import
H H19n_tm_fact_only InvCoverAfterSeenSwap "" HMAX=4 EMAX=1 $Q $AD 'Mode={"tm_fact_only"}'
H H19n_tm_fact_only_sync InvMarkSync "" HMAX=4 EMAX=1 $Q $AD 'Mode={"tm_fact_only"}'
H H19n_tm_no_fq InvCoverAfterSeenSwap "" HMAX=4 EMAX=1 $Q $AD NFQ=1 ND=1 'Mode={"tm_no_fq"}'
H H19c_tm_no_fq_nofq $IK "" HMAX=4 EMAX=1 $Q $AD NFQ=0 'Mode={"tm_no_fq"}'
# (4) only the record's own shard cleared: indistinguishable with one shard, found with two
H H19c_clear_own_1s $IK "" HMAX=4 EMAX=1 $Q $AD 'Mode={"clear_own"}'
H H19n_clear_own_2s InvCoverAfterSeenSwap "" HMAX=4 EMAX=1 $Q $AD NS=2 'Mode={"clear_own"}'
H H19n_clear_own_2s_slot InvSlotTenure "" HMAX=4 EMAX=1 $Q $AD NS=2 'Mode={"clear_own"}'
H H19o_clear_own_readcmp_2s $IK "" HMAX=4 EMAX=2 $Q $AD NS=2 NFQ=1 HotOn=TRUE 'Mode={"clear_own", "readcmp"}'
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
# ---- positive controls.  Outside the premise (A defective in its first tenure), ABA + hot-only, ForceQueue import, one and two shards
H H19_adef_aba_1s TypeOK,$IK,$IV,$I6 "" HMAX=4 EMAX=2 $Q $AD $V19
H H19_adef_aba_2s TypeOK,$IK,$IV,$I6 "" HMAX=4 EMAX=2 $Q $AD $V19 NS=2
# inside the premise, every adversarial emitter, the same
H H19_text_q_1s TypeOK,$I8,$IK,$IV "" HMAX=4 EMAX=2 $Q $V19
H H19_text_q_2s TypeOK,$I8,$IK,$IV "" HMAX=4 EMAX=2 $Q $V19 NS=2
# ---- lazy implementation: (i) "dual" - physical slot and lazy copy read the same in every state; (ii) "lazy" under the VIEW that
# replaces a slot by what it reads as - distinct states equal to the physical run
H H19_dual_adef_aba_2s InvLazyEq,$IK "" HMAX=4 EMAX=2 $Q $AD $V19 NS=2 'Mode={"dual"}'
CFGEXTRA='VIEW ViewLazy' H H19_lazyview_adef_aba_2s TypeOK,$IK,$I6 "" HMAX=4 EMAX=2 $Q $AD $V19 NS=2 'Mode={"lazy"}'
H H19_dual_text_q_2s InvLazyEq "" HMAX=4 EMAX=2 $Q $V19 NS=2 'Mode={"dual"}'
CFGEXTRA='VIEW ViewLazy' H H19_lazyview_text_q_2s TypeOK,$I8,$IK "" HMAX=4 EMAX=2 $Q $V19 NS=2 'Mode={"lazy"}'
H H19o_lazy_noview_adef_aba_2s TypeOK,$IK,$I6 "" HMAX=4 EMAX=2 $Q $AD $V19 NS=2 'Mode={"lazy"}'
C() { python3 cmp19.py "$@" | while read -r l; do echo "$(date +%H:%M:%S) NOTE cmp $l" >> results.log; done; }
C H19_lazyview_adef_aba_2s=H19_adef_aba_2s H19_lazyview_text_q_2s=H19_text_q_2s H19c_clear_own_1s=H19r_tenure_adef_swap1
