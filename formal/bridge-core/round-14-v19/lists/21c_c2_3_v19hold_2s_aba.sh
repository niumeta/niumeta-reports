#!/bin/bash
# (list 21 re-cut, part 2: two shards at block height 4, each run with its own limit; bounded results are reported as such)
# TLA-14 C.2 #3: the tenure slot of 10.4 (2) v19 on CoreV19Hold - marker written with the cursor by all three kinds of import
# (deposit, coverage fact, ForceQueue entry: NFQ = 1), two shards (NS = 2), hot-only executeHot (HotOn), lazy implementation.
# Names: H19_ positive, ..n_ negative control (must be found), ..o_ observation, ..p_ probe (violated = reachable), ..c_ side check.
cd 〈模型目录〉/v19; export TMO=${TMO:-2400}
H() { ./hold19.sh "$@"; }
I8=InvHeldNotSpent,InvUnlockNeedsCover,InvUnlockAfterSwap,InvForgedContained,InvNoOrphanShare,InvExitIncludesHeld,InvExitNoForged,InvUnlockContinues
I5=InvHeldNotSpent,InvNoOrphanShare,InvExitIncludesHeld,InvExitNoForged,InvUnlockContinues   # the five that do not depend on the premise (list 21e)
IK=InvCoverAfterNewFact,InvCoverAfterSeenSwap; IV=InvMarkSync,InvSlotTenure
Q='OPS=0 FDEB=0 ExitOn=FALSE StallOn=FALSE'; AD='ADef=TRUE Rogue=FALSE OldPost=FALSE'
V19='NFQ=1 HotOn=TRUE PrePost=TRUE EdgeOn=TRUE'
V1='NFQ=1 HotOn=TRUE PrePost=TRUE EdgeOn=TRUE NS=2'
TMO=3600 TMOCAP=3600 H H19_adef_e1_2s TypeOK,$IK,$IV,$I5 "" HMAX=4 EMAX=1 $Q $AD $V1
TMO=3600 TMOCAP=3600 H H19_adef_aba_2s TypeOK,$IK,$IV,$I5 "" HMAX=4 EMAX=2 $Q $AD $V1
