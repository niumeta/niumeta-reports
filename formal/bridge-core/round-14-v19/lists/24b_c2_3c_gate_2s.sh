#!/bin/bash
# TLA-14 C.2 #3c, two shards at block height 3 (replaces H19_gate_ab_q_e1_2s of list 24, which is HMAX = 4 and too large)
cd 〈模型目录〉/v19; export TMO=${TMO:-2400}
H() { ./hold19.sh "$@"; }
I8=InvHeldNotSpent,InvUnlockNeedsCover,InvUnlockAfterSwap,InvForgedContained,InvNoOrphanShare,InvExitIncludesHeld,InvExitNoForged,InvUnlockContinues
IK=InvCoverAfterNewFact,InvCoverAfterSeenSwap; IV=InvMarkSync,InvSlotTenure
Q='OPS=0 FDEB=0 ExitOn=FALSE StallOn=FALSE'
H H19n_gate_alpha_oldpost_2s_h3 InvUnlockNeedsCover "" HMAX=3 NS=2 EMAX=2 $Q Rogue=FALSE 'Mode={"anysrc", "no_beta"}'
H H19_gate_ab_q_e1_2s_h3 TypeOK,$I8,$IK,$IV "" HMAX=3 NS=2 EMAX=1 $Q PrePost=TRUE EdgeOn=TRUE NFQ=1 HotOn=TRUE 'Mode={"anysrc"}'
