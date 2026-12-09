#!/bin/bash
# TLA-14 C.2 #3a: rerun of M19_adef_aba_v19 (merged model, ADef, ABA + hot-only, ForceQueue records).  The first run stalled: the
# JVM stopped making progress at 19:27 with 152 282 458 distinct states and 22 184 on the queue and sat idle until its 2 400 s limit
# (no error in tlc.log).  Same configuration, limit 5 400 s.
cd 〈模型目录〉/v19
IP=InvNoFakeEffect,InvEffMono,InvNoStaleRegFact
I5=InvHeldNotSpent,InvNoOrphanShare,InvExitIncludesHeld,InvExitNoForged,InvUnlockContinues
IK=InvCoverAfterNewFact,InvCoverAfterSeenSwap; IV=InvMarkSync,InvSlotTenure
TMO=5400 TMOCAP=5400 ./merged19.sh M19_adef_aba_v19_long TypeOK,$IP,$IK,$IV,$I5 "" ADef=TRUE NFQ=1 HotOn=TRUE
