#!/bin/bash
# Two runs added by the main session during the round (ES-D3 v17 24; decisions pending CORE v18):
# (1) ABA negative control: A is current again; an event A emitted in its OLD tenure, or while it was not current, and
#     imported late must not unlock.  Candidate "tstart": a coverage event counts only if emitted at / after the start of the
#     emitter's CURRENT tenure.  Without that lower bound (the v17 text) the control is violated.
# (2) when the import cursor moves: at the in-block acceptance ("block") or only when the import has passed all three legs
#     ("all3"); both FFG proofs forged at the same time.
cd 〈模型目录〉/v17; export TMO=${TMO:-900}
H() { ./hold17.sh "$@"; }
I8=InvHeldNotSpent,InvUnlockNeedsCover,InvUnlockAfterSwap,InvForgedContained,InvNoOrphanShare,InvExitIncludesHeld,InvExitNoForged,InvUnlockContinues
IK=InvCoverAfterNewFact,InvCoverAfterSeenSwap
A2='HMAX=4 EMAX=2 OPS=0 FDEB=0 ExitOn=FALSE StallOn=FALSE'
OP='Rogue=FALSE'                                   # A emits while NOT current (era 1), premise of 10.4 intact
AD='ADef=TRUE Rogue=FALSE OldPost=FALSE'           # A emitted an oversized fact in its OLD tenure (era 0)
# ---- (1a) emitted while not current, imported after A is current again
H H17x_aba_oldpost InvUnlockNeedsCover "" $A2 $OP
H H17c_aba_tstart_oldpost TypeOK,$I8 "" $A2 $OP 'Mode={"tstart"}'
H H17c_aba_tstart_oldpost_full TypeOK,$I8 "" HMAX=4 EMAX=2 $OP 'Mode={"tstart"}'
# ---- (1b) emitted in the OLD tenure, imported only in the new tenure ("late_only")
H H17x_aba_late_adef InvUnlockNeedsCover,$IK "" $A2 $AD 'Mode={"late_only"}'
H H17c_aba_tstart_late_adef InvUnlockNeedsCover,$IK "" $A2 $AD 'Mode={"tstart", "late_only"}'
# ---- (1c) the same emitter, the fact imported in the OLD tenure or late (all paths): what the lower bound does not cover
H H17x_aba_adef $IK "" $A2 $AD
H H17x_aba_tstart_adef $IK "" $A2 $AD 'Mode={"tstart"}'
H H17c_aba_tenure_adef $IK "" $A2 $AD 'Mode={"tenure"}'
H H17c_aba_tenure_oldpost TypeOK,$I8 "" $A2 $OP 'Mode={"tenure"}'
H H17n_aba_keep $IK "" $A2 $AD 'Mode={"aba_keep"}'
# ---- (2) import cursor: where it moves
Cu() { ./cur17.sh "$@"; }
IC=TypeOK,InvCursorReachable,InvNoFakeEffect,InvEffMono
PROPS=CurMono Cu C17n_block_ffgbroken $IC CurMono 'CurMode="block"'
Cu C17o_block_ffgbroken_fake_never_effective InvNoFakeEffect "" 'CurMode="block"'
Cu C17o_block_ffgbroken_stall ProbeNoImportAfterFake "" 'CurMode="block"'
PROPS=CurMono Cu C17_all3_ffgbroken $IC CurMono 'CurMode="all3"'
Cu C17p_all3_ffgbroken_import_after_fake ProbeNoImportAfterFake "" 'CurMode="all3"'
Cu C17p_all3_all_done ProbeNotAllDone "" 'CurMode="all3"'
Cu C17_block_ffgsound TypeOK,InvCursorReachable,InvNoFakeEffect "" 'CurMode="block"' FFGBroken=FALSE
Cu C17o_block_ffgsound_effmono InvEffMono "" 'CurMode="block"' FFGBroken=FALSE
Cu C17o_block_inorder_effmono TypeOK,InvCursorReachable,InvEffMono "" 'CurMode="block"' FFGBroken=FALSE 'Mode={"inorder"}'
Cu C17n_all3_nocheck InvEffMono "" 'CurMode="all3"' 'Mode={"nocheck"}'
Cu C17o_block_fake_reachable InvCursorReachable "" 'CurMode="block"' FAKE=4
Cu C17p_block_fake_reachable_resumes ProbeNoImportAfterFake "" 'CurMode="block"' FAKE=4
Cu C17n_all3_glccap InvNoFakeEffect "" 'CurMode="all3"' GLCCap=TRUE
Cu C17o_all3_big TypeOK,InvCursorReachable,InvNoFakeEffect,InvEffMono "" 'CurMode="all3"' NMAX=9 ND=4 MAT=2
