#!/bin/bash
# TLA-14 C.2 #3: the configuration of H18c_tenure_all (now exhausted on CoreV18Hold: 254 516 446) on the v19 module with the v19
# additions off (NFQ = 0, HotOn = FALSE): one more regression pair, and the exhaustive neighbour of the bounded H19_text_all
# (v19 text, every emitter, pre-install / install-block events, user ops / forced debit / exit / stall, ABA).
cd 〈模型目录〉/v19
I8=InvHeldNotSpent,InvUnlockNeedsCover,InvUnlockAfterSwap,InvForgedContained,InvNoOrphanShare,InvExitIncludesHeld,InvExitNoForged,InvUnlockContinues
IK=InvCoverAfterNewFact,InvCoverAfterSeenSwap; IV=InvMarkSync,InvSlotTenure
TMO=5400 TMOCAP=5400 ./hold19.sh H19r_tenure_all TypeOK,$I8,$IK,$IV "" HMAX=4 EMAX=2 PrePost=TRUE EdgeOn=TRUE
python3 cmp19.py H19r_tenure_all=H18c_tenure_all | while read -r l; do echo "$(date +%H:%M:%S) NOTE cmp $l" >> results.log; done
