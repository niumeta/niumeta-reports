#!/bin/bash
# V248 (takeover of round 13, 2026-12-05): the two items of handover 1.151 in the wording of ES-D11-CORE v18 appendix C.2 #3a / #3b,
# on top of list 55 (V149).  Modules CoreV18Cursor / CoreV18Hold (see their headers).
# Names: C18_/H18_ positive, ..n_ negative control (must be found), ..x_ text where a property FAILS (finding), ..c_ candidate fix,
# ..o_ observation, ..p_ probe (violated = reachable), ..r_ regression against CoreV17*.
cd 〈模型目录〉/v17; export TMO=${TMO:-900}
Cu() { ./cur18.sh "$@"; }
H() { ./hold18.sh "$@"; }
# ---- (3a) import cursor: where it moves; liveness as a temporal property (weak fairness of the honest pipeline)
IC=TypeOK,InvCursorReachable,InvNoFakeEffect,InvEffMono,InvNoStaleRegFact
Cu C18_all3 $IC CurMono 'CurMode="all3"'
SPECNAME=FairSpec Cu C18_all3_live $IC PImportLive 'CurMode="all3"' 'Mode={"room"}'
SPECNAME=FairSpec Cu C18_all3_sorted_live $IC PImportLive 'CurMode="all3"' 'Mode={"room", "sorted"}'
SPECNAME=FairSpec Cu C18n_block_live "" PImportLive 'CurMode="block"' 'Mode={"room"}'
SPECNAME=FairSpec Cu C18_block_ffgsound_live TypeOK,InvCursorReachable PImportLive 'CurMode="block"' 'Mode={"room"}' FFGBroken=FALSE
SPECNAME=FairSpec Cu C18o_block_fake4_live "" PImportLive 'CurMode="block"' 'Mode={"room"}' FAKE=4
Cu C18n_block_no_new_after_fake ProbeNoNewAfterFake "" 'CurMode="block"'
Cu C18p_all3_new_after_fake ProbeNoNewAfterFake "" 'CurMode="all3"'
Cu C18p_all3_all_done ProbeNotAllDone "" 'CurMode="all3"'
Cu C18n_all3_nocheck_stale InvNoStaleRegFact "" 'CurMode="all3"' 'Mode={"nocheck"}'
Cu C18n_block_stale InvNoStaleRegFact "" 'CurMode="block"' FFGBroken=FALSE
Cu C18o_block_inorder_stale InvNoStaleRegFact,InvEffMono "" 'CurMode="block"' FFGBroken=FALSE 'Mode={"inorder"}'
Cu C18p_all3_drop ProbeNoDrop "" 'CurMode="all3"'
Cu C18o_all3_sorted_drop ProbeNoDrop "" 'CurMode="all3"' 'Mode={"sorted"}'
Cu C18n_all3_glccap InvNoFakeEffect "" 'CurMode="all3"' GLCCap=TRUE
Cu C18_all3_big $IC "" 'CurMode="all3"' NMAX=9 ND=4 MAT=2 SW=4
SPECNAME=FairSpec Cu C18_all3_big_live $IC PImportLive 'CurMode="all3"' NMAX=9 ND=4 MAT=2 SW=4 'Mode={"room", "sorted"}'
# ---- (3b) ABA / emission lower bound.  v18 text = Mode {"tstart"}
I8=InvHeldNotSpent,InvUnlockNeedsCover,InvUnlockAfterSwap,InvForgedContained,InvNoOrphanShare,InvExitIncludesHeld,InvExitNoForged,InvUnlockContinues
IK=InvCoverAfterNewFact,InvCoverAfterSeenSwap
Q='OPS=0 FDEB=0 ExitOn=FALSE StallOn=FALSE'
H H18r_text TypeOK,$I8 "" HMAX=4                                                     # = H17_text (9 606 816 distinct)
# emitted BEFORE installation (B in era 0), one swap
H H18x_pre_v17text InvUnlockNeedsCover "" HMAX=4 EMAX=1 $Q Rogue=FALSE OldPost=FALSE PrePost=TRUE
H H18_pre_tstart TypeOK,$I8 "" HMAX=4 EMAX=1 $Q Rogue=FALSE OldPost=FALSE PrePost=TRUE 'Mode={"tstart"}'
# the install block: >= accepts the event emitted before executeHot in the same block, > (v18 text) does not
H H18o_edge_ge_swap1 InvUnlockNeedsCover "" HMAX=4 EMAX=1 $Q Rogue=FALSE OldPost=FALSE EdgeOn=TRUE 'Mode={"tstart_ge"}'
H H18o_edge_ge_aba InvUnlockNeedsCover "" HMAX=4 EMAX=2 $Q Rogue=FALSE OldPost=FALSE EdgeOn=TRUE 'Mode={"tstart_ge"}'
H H18_edge_tstart TypeOK,$I8 "" HMAX=4 EMAX=2 $Q Rogue=FALSE OldPost=FALSE EdgeOn=TRUE 'Mode={"tstart"}'
# liveness side of the lower bound: genuinely covered unlocks in B's tenure and in A's second tenure stay reachable
H H18p_tstart_era1_good_unlock ProbeNoEra1GoodUnlock "" HMAX=4 EMAX=1 $Q Rogue=FALSE OldPost=FALSE 'Mode={"tstart"}'
H H18p_tstart_era2_good_unlock ProbeNoEra2GoodUnlock "" HMAX=4 EMAX=2 $Q Rogue=FALSE OldPost=FALSE 'Mode={"tstart"}'
# the whole v18 text, premise of 10.4 intact (no ADef), every adversarial emitter, ABA
H H18_v18text_all_q TypeOK,$I8,$IK "" HMAX=4 EMAX=2 $Q PrePost=TRUE EdgeOn=TRUE 'Mode={"tstart"}'
H H18_v18text_all TypeOK,$I8,$IK "" HMAX=4 EMAX=2 PrePost=TRUE EdgeOn=TRUE 'Mode={"tstart"}'
# what the v18 text does NOT cover: the predecessor exported an oversized fact while current (ADef); slot only replaced by a FACT of the successor
AD='ADef=TRUE Rogue=FALSE OldPost=FALSE'
H H18x_v18text_adef_swap1 $IK "" HMAX=4 EMAX=1 $Q $AD 'Mode={"tstart"}'
H H18x_v18text_adef_aba $IK "" HMAX=4 EMAX=2 $Q $AD 'Mode={"tstart"}'
# candidate "tenure" (slot keyed by the tenure of the basis state of ANY import + the lower bound) under every emitter
H H18c_tenure_adef_swap1 $IK "" HMAX=4 EMAX=1 $Q $AD 'Mode={"tenure"}'
H H18c_tenure_adef_aba $IK "" HMAX=4 EMAX=2 $Q $AD PrePost=TRUE EdgeOn=TRUE 'Mode={"tenure"}'
H H18c_tenure_all TypeOK,$I8,$IK "" HMAX=4 EMAX=2 PrePost=TRUE EdgeOn=TRUE 'Mode={"tenure"}'
H H18p_tenure_era2_good_unlock ProbeNoEra2GoodUnlock "" HMAX=4 EMAX=2 $Q Rogue=FALSE OldPost=FALSE 'Mode={"tenure"}'
