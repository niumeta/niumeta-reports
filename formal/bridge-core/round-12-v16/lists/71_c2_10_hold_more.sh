#!/bin/bash
# C.2 #10, addendum: three deposits (the unlock continues block after block without a new fact; K_UNLOCK = 1) in cut-down
# configurations (the full ND = 3 runs of list 14 were stopped by PID / skipped: > 7e7 states).
cd 〈模型目录〉/v16; export TMO=900
ALL=TypeOK,InvHeldNotSpent,InvUnlockNeedsCover,InvUnlockAfterSwap,InvForgedContained,InvExitIncludesHeld,InvExitNoForged,InvUnlockContinues
./hold16.sh H16_nd3_plain $ALL "" ND=3 NOM=1 HMAX=6 Rogue=FALSE OldReg=FALSE SwapOn=FALSE StallOn=FALSE
./hold16.sh H16_nd3_stall $ALL "" ND=3 NOM=1 HMAX=6 Rogue=FALSE OldReg=FALSE SwapOn=FALSE OPS=0 FDEB=0
./hold16.sh H16_nd3_src $ALL "" ND=3 NOM=1 HMAX=5 StallOn=FALSE OPS=0 FDEB=0 ExitOn=FALSE
./hold16.sh H16n_nd3_need_new_fact TypeOK,InvUnlockContinues "" ND=3 NOM=1 HMAX=6 Rogue=FALSE OldReg=FALSE SwapOn=FALSE StallOn=FALSE 'Mode={"need_new_fact"}'
MCEXTRA='ProbeNoThreeUnlocks == ~(unl >= 2 /\ recs = {} /\ minted = 3)' ./hold16.sh H16p_nd3_all_unlocked TypeOK,ProbeNoThreeUnlocks "" ND=3 NOM=1 HMAX=6 Rogue=FALSE OldReg=FALSE SwapOn=FALSE StallOn=FALSE NF=0
