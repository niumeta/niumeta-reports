#!/bin/bash
# TLA-14 C.2 #3a: the merged model with user ops / forced debit / exit / stall in configurations that can be exhausted (the
# all-emitter one, M19_text_ops_e1 of list 23b, is > 3.8e8 states; the rest of list 23b - ABA with ops - is larger still and is
# replaced by this list).  Emitters restricted to the two that do not depend on the install block (contract X, A while not
# current); then ABA with ops and no adversarial emitter; then the v19 additions on the merged model.
cd 〈模型目录〉/v19; export TMO=${TMO:-2400}
Mg() { ./merged19.sh "$@"; }
IP=InvNoFakeEffect,InvEffMono,InvNoStaleRegFact
I8=InvHeldNotSpent,InvUnlockNeedsCover,InvUnlockAfterSwap,InvForgedContained,InvNoOrphanShare,InvExitIncludesHeld,InvExitNoForged,InvUnlockContinues
I5=InvHeldNotSpent,InvNoOrphanShare,InvExitIncludesHeld,InvExitNoForged,InvUnlockContinues
IK=InvCoverAfterNewFact,InvCoverAfterSeenSwap; IV=InvMarkSync,InvSlotTenure
OPSON='OPS=1 FDEB=1 ExitOn=TRUE StallOn=TRUE'
Mg M19_ops_e1_ro TypeOK,$IP,$I8,$IK,$IV "" EMAX=1 Rogue=TRUE OldPost=TRUE $OPSON
Mg M19_ops_aba_none TypeOK,$IP,$I8,$IK,$IV "" EMAX=2 $OPSON
