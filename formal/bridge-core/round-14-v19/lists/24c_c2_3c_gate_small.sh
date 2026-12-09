#!/bin/bash
# TLA-14 C.2 #3c, exhaustive positives emitter by emitter (the all-in-one H19_gate_ab_q of list 24 is 1e8+ states): alpha + beta in
# the slot update, NO source check at admission; each configuration is the one of a negative control of list 24 that is found.
cd 〈模型目录〉/v19; export TMO=${TMO:-2400}
H() { ./hold19.sh "$@"; }
I8=InvHeldNotSpent,InvUnlockNeedsCover,InvUnlockAfterSwap,InvForgedContained,InvNoOrphanShare,InvExitIncludesHeld,InvExitNoForged,InvUnlockContinues
IK=InvCoverAfterNewFact,InvCoverAfterSeenSwap; IV=InvMarkSync,InvSlotTenure
Q='OPS=0 FDEB=0 ExitOn=FALSE StallOn=FALSE'; A='Mode={"anysrc"}'
H H19_gate_ab_oldpost TypeOK,$I8,$IK,$IV "" HMAX=4 EMAX=2 $Q Rogue=FALSE "$A"
H H19_gate_ab_prepost TypeOK,$I8,$IK,$IV "" HMAX=4 EMAX=1 $Q Rogue=FALSE OldPost=FALSE PrePost=TRUE "$A"
H H19_gate_ab_edge TypeOK,$I8,$IK,$IV "" HMAX=4 EMAX=1 $Q Rogue=FALSE OldPost=FALSE EdgeOn=TRUE "$A"
H H19_gate_ab_edge_hot TypeOK,$I8,$IK,$IV "" HMAX=4 EMAX=1 $Q Rogue=FALSE OldPost=FALSE EdgeOn=TRUE HotOn=TRUE "$A"
H H19_gate_ab_all_e1 TypeOK,$I8,$IK,$IV "" HMAX=4 EMAX=1 $Q PrePost=TRUE EdgeOn=TRUE NFQ=1 HotOn=TRUE "$A"
H H19_gate_ab_all_aba TypeOK,$I8,$IK,$IV "" HMAX=4 EMAX=2 $Q PrePost=TRUE EdgeOn=TRUE "$A"
# the gate with the source check at admission present as well (the v19 text): the two gates never disagree - probe: a fact that
# passes admission is never refused by the gate (GateOK is implied by SourceOK in the model; stated here as a run for the record)
H H19c_gate_noop_text TypeOK,$I8,$IK,$IV "" HMAX=4 EMAX=2 $Q PrePost=TRUE EdgeOn=TRUE 'Mode={"no_alpha", "no_beta"}'
C() { python3 cmp19.py "$@" | while read -r l; do echo "$(date +%H:%M:%S) NOTE cmp $l" >> results.log; done; }
C H19c_gate_noop_text=H19r_tenure_slotsrc_all
