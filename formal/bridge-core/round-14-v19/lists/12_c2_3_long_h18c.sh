#!/bin/bash
# TLA-14 C.2 #3, long run 1: H18c_tenure_all - CoreV18Hold, the configuration of round 13 unchanged (candidate "tenure", every
# adversarial emitter, pre-install / install-block events, user ops / forced debit / exit / stall, ABA); round 13: bounded, 47.9e6.
# Single-run limit 6 h.
cd 〈模型目录〉/v19
I8=InvHeldNotSpent,InvUnlockNeedsCover,InvUnlockAfterSwap,InvForgedContained,InvNoOrphanShare,InvExitIncludesHeld,InvExitNoForged,InvUnlockContinues
IK=InvCoverAfterNewFact,InvCoverAfterSeenSwap
TMO=21600 TMOCAP=21600 ./hold18.sh H18c_tenure_all TypeOK,$I8,$IK "" HMAX=4 EMAX=2 PrePost=TRUE EdgeOn=TRUE 'Mode={"tenure"}'
