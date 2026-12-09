#!/bin/bash
# TLA-14 C.2 #3a, second part: the merged model with user ops / forced debits / exit / stall (the configurations in which all eight
# invariants are exercised: Spend, Forced, Exit exist), with the v19 additions (ForceQueue import, hot-only), with several real
# records of one key in transit, and liveness at block height 3.
cd 〈模型目录〉/v19; export TMO=${TMO:-2400}
Mg() { ./merged19.sh "$@"; }
IP=InvNoFakeEffect,InvEffMono,InvNoStaleRegFact
I8=InvHeldNotSpent,InvUnlockNeedsCover,InvUnlockAfterSwap,InvForgedContained,InvNoOrphanShare,InvExitIncludesHeld,InvExitNoForged,InvUnlockContinues
I5=InvHeldNotSpent,InvNoOrphanShare,InvExitIncludesHeld,InvExitNoForged,InvUnlockContinues
IK=InvCoverAfterNewFact,InvCoverAfterSeenSwap; IV=InvMarkSync,InvSlotTenure
ALLE='Rogue=TRUE OldPost=TRUE PrePost=TRUE EdgeOn=TRUE'; OPSON='OPS=1 FDEB=1 ExitOn=TRUE StallOn=TRUE'
# probes in the ops configuration (shares move and unlock, exit happens)
Mg M19p_ops_share_unlock ProbeNoShareUnlock "" EMAX=1 $OPSON
Mg M19p_ops_drop_ignored ProbeNoDrop "" EMAX=1 $OPSON 'Mode={"dups"}'
# liveness, larger
SPECNAME=FairSpec Mg M19_live_h3_aba_dups TypeOK,$IP PImportLive NF=0 NFQ=1 HMAX=3 EMAX=2 HotOn=TRUE 'Mode={"dups"}'
SPECNAME=FairSpec Mg M19_live_h3_e1_alle TypeOK,$IP PImportLive NF=0 NFQ=1 HMAX=3 EMAX=1 $ALLE
# all eight on one model: ops on, one swap, every emitter
Mg M19_text_ops_e1 TypeOK,$IP,$I8,$IK,$IV CurMono EMAX=1 $ALLE $OPSON
# ... ABA, ops on, the ABA-relevant emitter (A while not current) only; then every emitter (own limit; bounded if it does not finish)
Mg M19_text_ops_aba_oldpost TypeOK,$IP,$I8,$IK,$IV "" EMAX=2 OldPost=TRUE $OPSON
Mg M19_adef_ops_aba TypeOK,$IP,$IK,$IV,$I5 "" EMAX=2 ADef=TRUE $OPSON
# v19 additions on the merged model: ForceQueue records and hot-only executeHot
Mg M19_adef_aba_v19 TypeOK,$IP,$IK,$IV,$I5 "" ADef=TRUE NFQ=1 HotOn=TRUE
Mg M19_text_e1_v19_dups TypeOK,$IP,$I8,$IK,$IV "" EMAX=1 $ALLE NFQ=1 HotOn=TRUE 'Mode={"dups"}' PMAX=3
TMO=3600 TMOCAP=3600 Mg M19_text_ops_aba TypeOK,$IP,$I8,$IK,$IV "" EMAX=2 $ALLE $OPSON
