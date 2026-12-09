#!/bin/bash
# TLA-14 C.2 #3, long run 2: H19_text_all - the v19 text on CoreV19Hold (one shard), everything on: every adversarial emitter,
# pre-install / install-block events, ABA + hot-only, ForceQueue import, user ops / forced debit / exit / stall.  Limit 6 h.
# H19_text_all_v18cfg: the same without the two v19 additions (NFQ = 0, HotOn = FALSE) = the configuration of H18c_tenure_all on the
# v19 module (expected: the same distinct states as H18c_tenure_all if both finish).
cd 〈模型目录〉/v19
I8=InvHeldNotSpent,InvUnlockNeedsCover,InvUnlockAfterSwap,InvForgedContained,InvNoOrphanShare,InvExitIncludesHeld,InvExitNoForged,InvUnlockContinues
IK=InvCoverAfterNewFact,InvCoverAfterSeenSwap; IV=InvMarkSync,InvSlotTenure
TMO=21600 TMOCAP=21600 ./hold19.sh H19_text_all TypeOK,$I8,$IK,$IV "" HMAX=4 EMAX=2 PrePost=TRUE EdgeOn=TRUE NFQ=1 HotOn=TRUE
