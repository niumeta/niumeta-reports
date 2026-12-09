#!/bin/bash
# TLA-14 C.2 #3a: the merged three-leg model CoreV19Merged (deposits-after-review + tenure slot of v19 + import in three legs with
# dedup keys and one forged record).  Defaults (merged19.sh): one shard, two deposit numbers, one forged mint, block height 4,
# EMAX = 2 (one swap + ABA), FFGBroken with the forged record carrying deposit key 1, at most two real records in transit, no user
# ops.  M19_ positive, ..n_ negative control (must be found), ..p_ probe (violated = reachable), ..o_ observation.
cd 〈模型目录〉/v19; export TMO=${TMO:-2400}
Mg() { ./merged19.sh "$@"; }
IP=InvNoFakeEffect,InvEffMono,InvNoStaleRegFact
I8=InvHeldNotSpent,InvUnlockNeedsCover,InvUnlockAfterSwap,InvForgedContained,InvNoOrphanShare,InvExitIncludesHeld,InvExitNoForged,InvUnlockContinues
I5=InvHeldNotSpent,InvNoOrphanShare,InvExitIncludesHeld,InvExitNoForged,InvUnlockContinues
IK=InvCoverAfterNewFact,InvCoverAfterSeenSwap; IV=InvMarkSync,InvSlotTenure
ALLE='Rogue=TRUE OldPost=TRUE PrePost=TRUE EdgeOn=TRUE'
# ---- probes
Mg M19p_drop ProbeNoDrop "" EMAX=1
Mg M19p_ignored ProbeNoIgnored "" EMAX=1 'Mode={"dups"}'
Mg M19p_eff_with_fake ProbeNoEffWithFake "" EMAX=1
Mg M19p_unlock ProbeNoUnlock "" EMAX=1
Mg M19p_good_unlock_aba ProbeNoGoodUnlockABA "" 'Mode={"gprobe"}'
Mg M19p_all_done ProbeNotAllDone "" EMAX=1 NF=0 NFQ=1
# ---- negative controls of the pipeline: (1) v17 text - cursor moves at the in-block acceptance
SPECNAME=FairSpec Mg M19n_block_live "" PImportLive 'CurMode="block"' NF=0 HMAX=2 EMAX=1
Mg M19n_block_stale InvNoStaleRegFact "" 'CurMode="block"' FFGBroken=FALSE EMAX=1
Mg M19n_block_cover InvCoverAfterSeenSwap "" 'CurMode="block"' FFGBroken=FALSE EMAX=1 ADef=TRUE
# (2) no re-check at usability
Mg M19n_nocheck_stale InvNoStaleRegFact "" 'Mode={"nocheck"}' EMAX=1
Mg M19n_nocheck_cover InvCoverAfterSeenSwap "" 'Mode={"nocheck"}' EMAX=1 ADef=TRUE
Mg M19n_nocheck_curmono "" CurMono 'Mode={"nocheck"}' EMAX=1
# (3) dedup key occupied at the in-block acceptance
SPECNAME=FairSpec Mg M19n_keyaccept_live "" PImportLive 'Mode={"key_accept"}' NF=0 HMAX=2 EMAX=1
# (4) guardian light client captured as well (outside the premise)
Mg M19n_glccap InvNoFakeEffect "" GLCCap=TRUE EMAX=1
# ---- negative controls of the slot rules, on the merged model
Mg M19n_v18slot_adef_aba $IK "" ADef=TRUE 'Mode={"v18slot"}'
Mg M19n_kreg_adef_aba $IK "" ADef=TRUE 'Mode={"kreg"}'
Mg M19n_tm_fact_only InvCoverAfterSeenSwap "" EMAX=1 ADef=TRUE 'Mode={"tm_fact_only"}'
Mg M19n_clear_late InvCoverAfterSeenSwap "" EMAX=1 ADef=TRUE 'Mode={"clear_late"}'
Mg M19n_no_cover InvUnlockNeedsCover "" EMAX=1 'Mode={"no_cover"}'
Mg M19n_anysrc_nogate InvUnlockNeedsCover "" EMAX=1 Rogue=TRUE 'Mode={"anysrc", "no_alpha", "no_beta"}'
Mg M19n_spend_held InvHeldNotSpent "" EMAX=1 OPS=1 'Mode={"spend_held"}'
Mg M19n_no_travel InvForgedContained "" EMAX=1 FDEB=1 'Mode={"no_travel"}'
Mg M19n_exit_spendable InvExitIncludesHeld "" EMAX=1 ExitOn=TRUE 'Mode={"exit_spendable"}'
Mg M19n_need_new_fact InvUnlockContinues "" EMAX=1 'Mode={"need_new_fact"}'
# ---- liveness (weak fairness of the honest pipeline; the forged submission is not fair)
SPECNAME=FairSpec Mg M19_live_h2 TypeOK,$IP PImportLive NF=0 NFQ=1 HMAX=2 EMAX=1
SPECNAME=FairSpec Mg M19_live_h2_dups TypeOK,$IP PImportLive NF=0 NFQ=1 HMAX=2 EMAX=1 'Mode={"dups"}'
SPECNAME=FairSpec Mg M19_live_h2_aba TypeOK,$IP PImportLive NF=0 NFQ=1 HMAX=2 EMAX=2 HotOn=TRUE
# ---- positive controls: outside the premise (ADef), one swap, then ABA; inside the premise with every emitter
Mg M19_adef_e1 TypeOK,$IP,$IK,$IV,$I5 CurMono EMAX=1 ADef=TRUE
Mg M19_text_e1 TypeOK,$IP,$I8,$IK,$IV "" EMAX=1 $ALLE
Mg M19_adef_aba TypeOK,$IP,$IK,$IV,$I5 "" ADef=TRUE
Mg M19_text_aba TypeOK,$IP,$I8,$IK,$IV "" $ALLE
