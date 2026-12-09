#!/bin/bash
# TLA-14 C.2 #3, regression first (appendix C running conditions): CoreV19Hold with the new switches off (NS = 1, NFQ = 0,
# HotOn = FALSE, Mode = {}) = CoreV18Hold / CoreV17Hold with the round-13 candidate "tenure" (+ "slot_src").  Expected distinct states:
# H18c_tenure_slotsrc_all 11 556 907; H18c_tenure_adef_aba 2 416 357; H18c_tenure_adef_swap1 109 809;
# H18c_anysrc_tenure_slotsrc_rogue 3 817 714 (alpha only: Mode {"anysrc", "no_beta"}); H17c_tenure_all 40 012 466; H17c_text_tenure_h5 35 898 384.
cd 〈模型目录〉/v19; export TMO=${TMO:-900}
H() { ./hold19.sh "$@"; }
I8=InvHeldNotSpent,InvUnlockNeedsCover,InvUnlockAfterSwap,InvForgedContained,InvNoOrphanShare,InvExitIncludesHeld,InvExitNoForged,InvUnlockContinues
IK=InvCoverAfterNewFact,InvCoverAfterSeenSwap; IV=InvMarkSync,InvSlotTenure
Q='OPS=0 FDEB=0 ExitOn=FALSE StallOn=FALSE'; AD='ADef=TRUE Rogue=FALSE OldPost=FALSE'
H H19r_tenure_adef_swap1 $IK,$IV "" HMAX=4 EMAX=1 $Q $AD
H H19r_tenure_adef_aba $IK,$IV "" HMAX=4 EMAX=2 $Q $AD PrePost=TRUE EdgeOn=TRUE
H H19r_tenure_slotsrc_all TypeOK,$I8,$IK,$IV "" HMAX=4 EMAX=2 $Q PrePost=TRUE EdgeOn=TRUE
H H19r_anysrc_alpha_rogue TypeOK,$I8 "" HMAX=4 'Mode={"anysrc", "no_beta"}' OldPost=FALSE
H H19r_tenure_all_noprepost TypeOK,$I8,$IK,$IV "" HMAX=4 EMAX=2
H H19r_text_h5 TypeOK,$I8,$IV "" HMAX=5
C() { python3 cmp19.py "$@" | while read -r l; do echo "$(date +%H:%M:%S) NOTE cmp $l" >> results.log; done; }
C H19r_tenure_adef_swap1=H18c_tenure_adef_swap1 H19r_tenure_adef_aba=H18c_tenure_adef_aba H19r_tenure_slotsrc_all=H18c_tenure_slotsrc_all H19r_anysrc_alpha_rogue=H18c_anysrc_tenure_slotsrc_rogue H19r_tenure_all_noprepost=H17c_tenure_all H19r_text_h5=H17c_text_tenure_h5
