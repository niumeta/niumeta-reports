#!/bin/bash
# follow-ups after lists/10_master.sh.  (1) #4 / R10-H1 (b) with P-iii switched off (D2 window open): lists/04 ran them with
# V10 without "dead", where a dead P-iii left in the cell also keeps P-ii out (N7-3 variant) - not the mechanism asked for.
# (2) #7 negative with the v9 fixed record.  (3) smaller variable-epoch runs.  (4) regression of the FINAL module.
cd "$(dirname "$0")/.."; export TMO=900
C="SunH=14 SunE=14 TMAX=84 Cap129=TRUE D2Closed=FALSE"; FN1='FN={129}'
NODEADP='V10={"sp", "ord", "disp", "xsel", "d2w", "pii"}'
V9ORDP='V10={"sp", "disp", "xsel", "d2w", "pii"}'
./d1x.sh D10_4_dev_e7_isolated TypeOK,InvDevReach,InvReanchorNotBlockedByK,InvNoRegress "" $C "$FN1" "$NODEADP"
./d1x.sh D10_4_dev_e7_isolated_fn TypeOK,InvDevReach,InvReanchorNotBlockedByK "" $C 'FN={10, 129}' "$NODEADP"
./d1x.sh D10n_4_v9order_e79_isolated TypeOK,InvReanchorNotBlockedByK "" $C "$FN1" "$V9ORDP" 'ELEN={7, 9}'
./d1x.sh D10x_R10H1b_isolated_e9  TypeOK,InvDevReach "" $C "$FN1" "$NODEADP" 'ELEN={9}'
./d1x.sh D10x_R10H1b_isolated_e79 TypeOK,InvDevReach "" $C "$FN1" "$NODEADP" 'ELEN={7, 9}'
./d1x.sh D10x_R10H1a_isolated TypeOK,InvDevReach "" $C "$FN1" V10=ALLP
# #7 negative: v9 fixed proposal record, no dead-proposal rule: the cell stays taken by the proposal that can no longer execute
G="SunH=14 SunE=14 TMAX=84 WitBreak=TRUE"
./d1x.sh D10n_7_nodead_fixedrec TypeOK,InvRecoverReach "" $G 'V10={"sp", "ord", "disp", "d2w", "xnew"}' T0Stay=TRUE
./d1x.sh D10o_7_fixedrec_dead   TypeOK,InvRecoverReach,InvDeadClearSafe,InvNoResurrect "" $G 'V10={"sp", "ord", "disp", "dead", "d2w", "xnew"}' T0Stay=TRUE
# #10 with Working free after the proposal (premise T0Stay), smaller than the run stopped in lists/04
./d1x.sh D10_10_veto1_lat1_fallback TypeOK,InvRecoverReachVeto,InvWriteFresh,InvNoRegress,TrackRec "" SunH=14 SunE=14 TMAX=77 V10=ALL VK=1 VLAT=1 T0Stay=TRUE
# #11 reduced (the TMAX 70 + WitBreak runs of lists/04 do not finish): horizon 49 d, witness chain intact / broken
FB="SunH=14 SunE=14 TMAX=49 SmallCap=TRUE FN={10} V10=ALL"
./d1x.sh D10_11b_d2open_nofoundation TypeOK,InvRecoverNoFoundation,InvRecoverTwoDomain "" $FB D2Closed=FALSE D2Cap=TRUE 'RForge="d2cap"'
./d1x.sh D10_11b_d2open_nofoundation_wb TypeOK,InvRecoverNoFoundation,InvRecoverTwoDomain "" $FB D2Closed=FALSE D2Cap=TRUE 'RForge="d2cap"' WitBreak=TRUE TMAX=42
./d1x.sh D10_11b_d2closed_d2cap TypeOK,InvRecoverNoFoundation,InvRecoverTwoDomain "" $FB D2Cap=TRUE 'RForge="d2cap"'
# N8-3 (I-67 last clause under P-ii): how far may the matured head lag for the vo lemma to hold?  (MaxProofLag = contract bound 26)
VC() { n=$1; inv=$2; shift 2; ./gen10.sh CoreV10VetoCap "$n" "$inv" "" "Slots = 9" "VoSlots = 5" "ReanchorAt = 47" "VIM = 26" "AgedIss = 47" "VCM = 1" "WithStops = TRUE" "WithVetoes = FALSE" "RecoverOn = TRUE" "RecLo = 2" "RecHi = 25" "RecNewer = TRUE" "DevOn = TRUE" "DevNewer = FALSE" "$@"; }
VC C10o_vo5_dev_lag6  InvVo "MaxProofLag = 6"
VC C10o_vo5_dev_lag13 InvVo "MaxProofLag = 13"
VC C10o_vo5_dev_lag20 InvVo "MaxProofLag = 20"
VC C10o_vo5_dev_lag21 InvVo "MaxProofLag = 21"
# #13 negative rec_displace: under v10 (authGen + "newer than act[0]") the mutation shows only while a small act[0] has authority
# inside a long trust window (lists/05 ran it with the window ending on day 14: no violation, D10n_13_rec_displace)
./d1x.sh D10n_13_rec_displace_inwindow TypeOK,InvRecoverNoDisplace "" SunH=70 SunE=70 TMAX=84 V10=ALL 'Mode={"rec_displace"}'
# B #20 again with a state predicate that does not fire in the transient state before the urgent proposal (lists/05: PRepl)
PR3='PRepl3 == (exited /\ repl = -1 /\ HasAuth /\ ~Aged /\ act0.f = 0 /\ D2On) => ReplEn'
MCEXTRA="$PR3" ./d1x.sh D10_20b_replace_after_exit TypeOK,PRepl3,InvRecoverReach "" SunH=14 SunE=14 TMAX=84 ExitMay=TRUE V10=ALL T0Stay=TRUE WithRepl=TRUE
MCEXTRA="$PR3" ./d1x.sh D10n_20b_rule4 TypeOK,PRepl3 "" SunH=14 SunE=14 TMAX=84 ExitMay=TRUE V10=ALL T0Stay=TRUE WithRepl=TRUE 'Mode={"rule4"}'
# variable real epoch length (7 or 9 days), smaller horizon
./d1x.sh D10_1_stay_e79 TypeOK,InvRecoverReach,InvNoForgedBySmall,InvWriteFresh,InvNoRegress,TrackRec "" SunH=14 SunE=14 TMAX=70 SmallCap=TRUE 'FN={10}' V10=ALL T0Stay=TRUE 'ELEN={7, 9}'
./d1x.sh D10_13_text_e79 TypeOK,InvRecoverReach,InvDeadClearSafe,InvNoResurrect,InvWriteFresh,InvNoRegress,TrackRec "" SunH=14 SunE=14 TMAX=70 WitBreak=TRUE V10=ALL T0Stay=TRUE 'ELEN={7, 9}'
# regression of the final module (V10 = {}) against the round-7 module, pairwise
I3=TypeOK,InvAuthBound,InvNoReEnable,InvChainAlive,InvNoTransientEnd,InvNoPostEndSmallTo129
R4=TypeOK,InvRecoverReachP,InvRecoverTwoDomain,InvRecoverNoDisplace
pair() { n=$1; shift; ./d1v9.sh "D10v2_$n" "$@"; ./d1x.sh "D10r2_$n" "$@"; }
pair text_prem      $R4 "" SunH=14 SunE=14 TMAX=84 WitBreak=TRUE
pair text_prem_cap  $R4 "" SunH=14 SunE=14 TMAX=84 WitBreak=TRUE SmallCap=TRUE 'FN={10}'
pair H2a_control_honest TypeOK,InvAuthHardCap "" SunH=35 SunE=35
pair auth_h28_e35_a $I3 BootLatch SunH=28 SunE=35 TMAX=70 'NVals={6, 10, 129}'
pair roster_n10 TypeOK,InvNoForcedExitByEnd "" SunH=14 SunE=14 TMAX=98 'NVals={10}' WithExit=TRUE
pair nofreeze_short TypeOK,InvNoFreeze "" SunH=14 SunE=14 TMAX=70 WithExit=TRUE OtherStall=TRUE
./d1x.sh D10r2_auth_h35_e35_grad_cap $I3 BootLatch SunH=35 SunE=35 TMAX=70 GradMay=TRUE SmallCap=TRUE
echo "$(date +%H:%M:%S) NOTE lists/07_follow.sh finished" >> results.log
