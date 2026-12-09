#!/bin/bash
# follow-ups (after lists/10_master.sh): R9-M1 with a Working set that never shrinks (ACTION_CONSTRAINT: the trace asked for)
cd "$(dirname "$0")/.."; export TMO=300
MCEXTRA='Mono == w'"'"' >= w' CFGEXTRA='ACTION_CONSTRAINT Mono' ./d1a.sh D9x_M1_cell_mono TypeOK,InvRecoverReachNoK "" SunH=14 SunE=14 TMAX=84 WitBreak=TRUE
MCEXTRA='Mono == w'"'"' >= w' CFGEXTRA='ACTION_CONSTRAINT Mono' ./d1a.sh D9x_H1_forged_small_mono TypeOK,InvRecoverReachNoCell "" SunH=14 SunE=14 TMAX=84 SmallCap=TRUE 'FN={10}'
./d1a.sh D9e_roster_grad_n10 TypeOK,InvNoForcedExitByEnd "" SunH=70 SunE=70 TMAX=84 GradMay=TRUE WithExit=TRUE 'NVals={10}'
# re-runs with the corrected premise ghost blkR (a pending proposal for the SAME record is not "kept out")
R4=TypeOK,InvRecoverReachP,InvRecoverTwoDomain,InvRecoverNoDisplace
G="SunH=14 SunE=14 TMAX=84 WitBreak=TRUE"; GX="SunH=14 SunE=14 TMAX=84 ExitMay=TRUE"
./d1a.sh D9r_text_prem          $R4 "" $G
./d1a.sh D9r_text_prem_exit     $R4 "" $GX
./d1a.sh D9n_rule4        TypeOK,InvRecoverReachP "" $GX 'Mode={"rule4"}'
./d1a.sh D9n_rec_matured  TypeOK,InvRecoverReachP "" $G 'Mode={"rec_matured"}'
./d1a.sh D9x_M1b_cell_ownrec    TypeOK,InvRecoverReachNoA  "" $G
TMO=600 ./d1a.sh D9r_text_prem_cap      $R4 "" $G SmallCap=TRUE 'FN={10}'
./d1a.sh D9e_roster_grad TypeOK,InvNoForcedExitByEnd "" SunH=70 SunE=70 TMAX=84 GradMay=TRUE WithExit=TRUE
# R9-M2 (1) again with a non-transient premise: every honest seat that would sign now has signed (Quiet); the invariant
# InvJoinReach of list 03b also fired in the transient state "the late seat signed first" (WS9x_M2_latejoin, WS9o_M2_latejoin_inset)
H3='{h1, h2, h3}'; A2='{a1, a2}'
M2X='Quiet == \A m \in SgnSet(Hon) : sSig[m] = now /\ sTgt[m] = STgt
PM2 == (MergeRule = "v9" /\ InEff /\ cond /\ Quiet) => \A m \in JoinSigs \ stopSet : Cardinality({h \in JoinSigs : sSig[h] = sSig[m]}) >= T_STOP'
MCEXTRA="$M2X" ./ws9b.sh WS9x_M2_latejoin_q   "$H3" "$A2" 2 3 PM2 5 5 2 TRUE 1 1 v9 ISSUE_W=2 Hold=2 CondFalseMax=2 InSetJoin=FALSE 'Late={h3}'
MCEXTRA="$M2X" ./ws9b.sh WS9o_M2_latejoin_q_inset "$H3" "$A2" 2 3 PM2 5 5 2 TRUE 1 1 v9 ISSUE_W=2 Hold=2 CondFalseMax=2 InSetJoin=TRUE 'Late={h3}'
# C.1 #4 vo capacity lemma under recovery entry: does it also fail when the recovered record is newer than the head at execution?
VC() { n=$1; inv=$2; shift 2; ./gen9.sh CoreV9VetoCap "$n" "$inv" "" "Slots = 9" "VoSlots = 5" "MaxProofLag = 26" "ReanchorAt = 47" "VIM = 26" "AgedIss = 47" "VCM = 1" "WithStops = TRUE" "WithVetoes = FALSE" "$@"; }
VC C9_vo5_recover_newer InvVo "RecoverOn = TRUE" "RecLo = 23" "RecHi = 25" "RecNewer = TRUE"
# C.1 #6 margin, exact days: a proposal at 16 d lands on day 37 (not before), one at 18 d (v8) on day 39 only
./rp9.sh P9m_at16_by36   InvLandsBy 'PD={16}' VB=0 VRP=0 VADD=0 LandBy=36
./rp9.sh P9n_at18_by37   InvLandsBy 'PD={18}' PROPMAX=18 VB=0 VRP=0 VADD=0 LandBy=37
# CoreV8BA counts the old state's age as stall + 1: "proposal at 16 d" is RpAt = 15 (the B9_repin_at16* lines of list 03b are age 17 = refused)
A="ExitRule=v6 KK=0 CapG=FALSE"
./ba9.sh B9_repin_age16_lag1 InvNoExit,InvUnbondM $A Lucky=99 NoRelent=TRUE PoolFix=1 Repin=on RpAt=15 RpLag=1 RpPropMax=16
./ba9.sh B9o_repin_age16_lag2 InvNoExit $A Lucky=99 NoRelent=TRUE PoolFix=1 Repin=on RpAt=15 RpLag=2 RpPropMax=16
for vb in 25 26 27; do ./rp9.sh P9t_vl12h_vb$vb InvRepinLands U=2 'PD={4, 18, 32}' VRP=0 VADD=0 VCAP=99 VLAT=1 VB=$vb; done
# C.1 #10: the two items of ../v7/lists/C4b.txt that ran to completion in round 6 (main model CoreV8, MixEnd off): 407 / 424 578 states
TMO=420 ./batch9.sh lists/C4b_done.txt
echo "$(date +%H:%M:%S) NOTE lists/07_follow.sh finished" >> results.log
