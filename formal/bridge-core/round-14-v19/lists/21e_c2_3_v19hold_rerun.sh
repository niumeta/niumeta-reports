#!/bin/bash
# TLA-14 C.2 #3, correction of lists 21b: the runs with ADef (registry A defective in its FIRST tenure - outside the premise of 10.4 (3))
# were given InvForgedContained among the "premise-independent" invariants.  It is not premise-independent: a defective current
# registry unlocks a forged mint in its own tenure (H19_adef_aba_1s: MintF, AdvEmit by A in tenure 0, Import, Block - 6 states), which
# is exactly what "outside the premise" means.  Rerun with the five invariants that do not depend on the premise (I5) + the two
# tenure properties (IK: every unlock after a later tenure is known is genuinely covered - forged mints included) + IV.
cd 〈模型目录〉/v19; export TMO=${TMO:-2400}
H() { ./hold19.sh "$@"; }
I5=InvHeldNotSpent,InvNoOrphanShare,InvExitIncludesHeld,InvExitNoForged,InvUnlockContinues
IK=InvCoverAfterNewFact,InvCoverAfterSeenSwap; IV=InvMarkSync,InvSlotTenure
Q='OPS=0 FDEB=0 ExitOn=FALSE StallOn=FALSE'; AD='ADef=TRUE Rogue=FALSE OldPost=FALSE'
V19='NFQ=1 HotOn=TRUE PrePost=TRUE EdgeOn=TRUE'; T3='HMAX=3 NS=2 NFQ=1 HotOn=TRUE'
C() { python3 cmp19.py "$@" | while read -r l; do echo "$(date +%H:%M:%S) NOTE cmp $l" >> results.log; done; }
H H19_adef_aba_1s TypeOK,$IK,$IV,$I5 "" HMAX=4 EMAX=2 $Q $AD $V19
CFGEXTRA='VIEW ViewLazy' H H19_lazyview_adef_aba_1s TypeOK,$IK,$I5 "" HMAX=4 EMAX=2 $Q $AD $V19 'Mode={"lazy"}'
H H19o_lazy_noview_adef_aba_1s TypeOK,$IK,$I5 "" HMAX=4 EMAX=2 $Q $AD $V19 'Mode={"lazy"}'
# two shards, block height 3, without the pre-install / install-block emitters (they are shard-independent and are covered by the
# one-shard runs and by H19_dual_adef_e1_2s_h3 of list 21b, which checks IK on the physical slots with them on)
H H19_adef_e1_2s_h3c TypeOK,$IK,$IV,$I5 "" $T3 EMAX=1 $Q $AD
CFGEXTRA='VIEW ViewLazy' H H19_lazyview_adef_e1_2s_h3c TypeOK,$IK,$I5 "" $T3 EMAX=1 $Q $AD 'Mode={"lazy"}'
H H19_adef_aba_2s_h3c TypeOK,$IK,$IV,$I5 "" $T3 EMAX=2 $Q $AD
H H19_text_q_e1_2s_h3 TypeOK,InvHeldNotSpent,InvUnlockNeedsCover,InvUnlockAfterSwap,InvForgedContained,InvNoOrphanShare,InvUnlockContinues,$IK,$IV "" $T3 EMAX=1 $Q PrePost=TRUE EdgeOn=TRUE
C H19_lazyview_adef_aba_1s=H19_adef_aba_1s H19_lazyview_adef_e1_2s_h3c=H19_adef_e1_2s_h3c
# ADef with user ops / forced debits / exit / stall (one shard): the five + the tenure properties
H H19_adef_aba_full_1s TypeOK,$IK,$IV,$I5 "" HMAX=4 EMAX=2 $AD $V19
