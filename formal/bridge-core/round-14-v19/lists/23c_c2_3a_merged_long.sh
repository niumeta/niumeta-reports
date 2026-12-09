#!/bin/bash
# TLA-14 C.2 #3a: M19_text_aba (the minimal configuration of the appendix inside the premise: one shard, two deposit numbers, one
# forged record, swap + ABA, block height 4, every adversarial emitter) did not finish in 2 400 s; same configuration, limit 3 h.
cd 〈模型目录〉/v19
IP=InvNoFakeEffect,InvEffMono,InvNoStaleRegFact
I8=InvHeldNotSpent,InvUnlockNeedsCover,InvUnlockAfterSwap,InvForgedContained,InvNoOrphanShare,InvExitIncludesHeld,InvExitNoForged,InvUnlockContinues
IK=InvCoverAfterNewFact,InvCoverAfterSeenSwap; IV=InvMarkSync,InvSlotTenure
TMO=10800 TMOCAP=10800 ./merged19.sh M19_text_aba_long TypeOK,$IP,$I8,$IK,$IV "" Rogue=TRUE OldPost=TRUE PrePost=TRUE EdgeOn=TRUE
