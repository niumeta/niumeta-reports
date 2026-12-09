#!/bin/bash
# V248: the "second gate" sentence of 10.4 (2) (TLA-12 O12-5: "even if the source check is not implemented a foreign event only lands in
# its own key").  Literal single slot: false (H17o_src_anysrc_literal).  Candidate: slot keyed by the tenure of the basis state and
# written only for the registry of that state ("tenure" + "slot_src"), source check at admission omitted ("anysrc").
cd 〈模型目录〉/v17; export TMO=${TMO:-900}
H() { ./hold18.sh "$@"; }
I8=InvHeldNotSpent,InvUnlockNeedsCover,InvUnlockAfterSwap,InvForgedContained,InvNoOrphanShare,InvExitIncludesHeld,InvExitNoForged,InvUnlockContinues
H H18x_anysrc_tenure InvUnlockNeedsCover "" HMAX=4 'Mode={"anysrc", "tenure"}' OldPost=FALSE
H H18c_anysrc_tenure_slotsrc_rogue TypeOK,$I8 "" HMAX=4 'Mode={"anysrc", "tenure", "slot_src"}' OldPost=FALSE
H H18o_anysrc_tenure_slotsrc_oldpost InvUnlockNeedsCover "" HMAX=4 EMAX=2 OPS=0 FDEB=0 ExitOn=FALSE StallOn=FALSE 'Mode={"anysrc", "tenure", "slot_src"}' Rogue=FALSE
H H18c_tenure_slotsrc_all TypeOK,$I8,InvCoverAfterNewFact,InvCoverAfterSeenSwap "" HMAX=4 EMAX=2 OPS=0 FDEB=0 ExitOn=FALSE StallOn=FALSE PrePost=TRUE EdgeOn=TRUE 'Mode={"tenure", "slot_src"}'
