#!/bin/bash
# TLA-14: two bounded runs given a longer limit (same configurations, new names so that the bounded runs stay on record):
# H19_gate_ab_q (C.2 #3c: alpha + beta, no source check at admission, every emitter, ABA + hot-only, ForceQueue import; 2.11e8 with
# 4.4e7 queued at 2 400 s) and H19_text_q_e1_2s_h3 (C.2 #3: two shards, premise intact, every emitter; 2.92e8 with 8.6e7 queued).
cd 〈模型目录〉/v19
H() { ./hold19.sh "$@"; }
I8=InvHeldNotSpent,InvUnlockNeedsCover,InvUnlockAfterSwap,InvForgedContained,InvNoOrphanShare,InvExitIncludesHeld,InvExitNoForged,InvUnlockContinues
IK=InvCoverAfterNewFact,InvCoverAfterSeenSwap; IV=InvMarkSync,InvSlotTenure
Q='OPS=0 FDEB=0 ExitOn=FALSE StallOn=FALSE'
TMO=5400 TMOCAP=5400 H H19_gate_ab_q_long TypeOK,$I8,$IK,$IV "" HMAX=4 EMAX=2 $Q PrePost=TRUE EdgeOn=TRUE NFQ=1 HotOn=TRUE 'Mode={"anysrc"}'
TMO=5400 TMOCAP=5400 H H19_text_q_e1_2s_h3_long TypeOK,InvHeldNotSpent,InvUnlockNeedsCover,InvUnlockAfterSwap,InvForgedContained,InvNoOrphanShare,InvUnlockContinues,$IK,$IV "" HMAX=3 NS=2 NFQ=1 HotOn=TRUE EMAX=1 $Q PrePost=TRUE EdgeOn=TRUE
