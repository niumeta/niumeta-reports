#!/bin/bash
# TLA-14 C.2 #3b: H18_v18text_all - CoreV18Hold, the configuration of round 13 unchanged (v18 text = Mode {"tstart"}, premise of
# 10.4 intact, every adversarial emitter, user ops / forced debit / exit / stall, ABA); round 13: bounded, 2.15e8.  Limit 6 h.
cd 〈模型目录〉/v19
I8=InvHeldNotSpent,InvUnlockNeedsCover,InvUnlockAfterSwap,InvForgedContained,InvNoOrphanShare,InvExitIncludesHeld,InvExitNoForged,InvUnlockContinues
IK=InvCoverAfterNewFact,InvCoverAfterSeenSwap
TMO=21600 TMOCAP=21600 ./hold18.sh H18_v18text_all TypeOK,$I8,$IK "" HMAX=4 EMAX=2 PrePost=TRUE EdgeOn=TRUE 'Mode={"tstart"}'
