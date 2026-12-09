#!/bin/bash
# V248: (1) two negative controls of list 50 whose configuration cannot reach the mutation (HMAX = 4 / one forced debit) - rerun in a
# configuration that can; (2) the mechanism of the "ABA re-start" in the v18 text isolated; (3) dedup keys of in-transit records
# (ES-D3 v18 19 #54 / 24 #3a): key occupied at the in-block acceptance vs consumed when the record takes effect.
cd 〈模型目录〉/v17; export TMO=${TMO:-900}
H7() { ./hold17.sh "$@"; }
H() { ./hold18.sh "$@"; }
Ck() { ./cur18k.sh "$@"; }
# ---- (1)
H7 H17n_timeout_unlock_h5 InvUnlockNeedsCover "" HMAX=5 'Mode={"timeout_unlock"}'
H7 H17n_a_del_at_zero_fdeb2 InvNoOrphanShare "" HMAX=4 FDEB=2 'Mode={"del_at_zero"}' Rogue=FALSE OldPost=FALSE EMAX=0
H7 H17n_a_del_at_zero_forged_fdeb2 InvForgedContained "" HMAX=4 FDEB=2 'Mode={"del_at_zero"}' Rogue=FALSE OldPost=FALSE EMAX=0
# ---- (2) v18 text ({"tstart"}), predecessor defective while current: once a fact of the address's NEW tenure is accepted, is every unlock genuine?
Q='OPS=0 FDEB=0 ExitOn=FALSE StallOn=FALSE'; AD='ADef=TRUE Rogue=FALSE OldPost=FALSE'
H H18x_v18text_adef_aba_newfact InvCoverAfterNewFact "" HMAX=4 EMAX=2 $Q $AD 'Mode={"tstart"}'
H H18o_v18text_adef_swap1_newfact InvCoverAfterNewFact "" HMAX=4 EMAX=1 $Q $AD 'Mode={"tstart"}'
H H18c_kreg_tstart_adef_aba InvCoverAfterNewFact,InvCoverAfterSeenSwap "" HMAX=4 EMAX=2 $Q $AD 'Mode={"tstart", "kreg"}'
# ---- (3)
IC=TypeOK,InvCursorReachable,InvNoFakeEffect,InvEffMono,InvNoStaleRegFact
SPECNAME=FairSpec Ck K18r_all3_live $IC PImportLive 'CurMode="all3"' 'Mode={"room"}'
SPECNAME=FairSpec Ck K18_all3_samekey_live $IC PImportLive 'CurMode="all3"' 'Mode={"room"}' FKEY=1
SPECNAME=FairSpec Ck K18n_all3_samekey_keyaccept_live "" PImportLive 'CurMode="all3"' 'Mode={"room", "key_accept"}' FKEY=1
SPECNAME=FairSpec Ck K18o_all3_ownkey_keyaccept_live $IC PImportLive 'CurMode="all3"' 'Mode={"room", "key_accept"}' FKEY=0
SPECNAME=FairSpec Ck K18_all3_samekey_sorted_live $IC PImportLive 'CurMode="all3"' 'Mode={"room", "sorted"}' FKEY=2
