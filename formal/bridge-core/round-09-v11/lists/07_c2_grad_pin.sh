#!/bin/bash
# W108r.  C.2 #11 (CoreV11Grad, two forms of the graduation cross-check), #12 (CoreV11Pin, successor key round by the
# START of its dealing window), #13 (D2-12 as a hard constraint: RForge = "d212"), and the per-episode form of the
# P-ii "proposable" bound of C.1 #2 (strict / non-strict header time, "<=" / "<").  Serial.
cd "$(dirname "$0")/.."; export TMO=420
# ---------------- #11
ALL=TypeOK,InvGradNeedsRun,InvNoClockGrad,InvDepositPostGrad,InvNoRestart,InvBackstopDepositOnly,InvNoColdForNewShard,InvFlipNotBlockedByLaterBad
X11='CrossMode="v11"'
./gr11.sh Gr11r_base ${ALL%,InvFlipNotBlockedByLaterBad},InvGradCross InvGradMonotone
./gr11.sh Gr11_base  $ALL InvGradMonotone "$X11"
./gr11.sh Gr11_newshard $ALL InvGradMonotone "$X11" Elig=FALSE
./gr11.sh Gr11p_grad ProbeNoGrad "" "$X11"
./gr11.sh Gr11_cross_segment_s TypeOK,InvGradCross11,InvGradCross10,InvGradCrossSeg,InvFlipNotBlockedByLaterBad "" "$X11" TrackBad=TRUE TMAX=11 SUNE=10 'NSet={9, 262}'
S="TrackBad=TRUE ForgePV=TRUE TMAX=10 SUNE=9 BACK=8"
./gr11.sh Gr11_forged_cleanG_s TypeOK,InvForgedFlipCleanG11 "" "$X11" $S 'NSet={9, 262}'
./gr11.sh Gr11_forged_seg_s    TypeOK,InvForgedSegCovered "" "$X11" $S 'NSet={9, 262}'
./gr11.sh Gr11o_forged_cleanG_allbad_s TypeOK,InvForgedFlipCleanG "" "$X11" $S 'NSet={9, 262}'
./gr11.sh Gr11_forged_cleanG TypeOK,InvForgedFlipCleanG11,InvForgedSegCovered "" "$X11" TrackBad=TRUE ForgePV=TRUE
# negative
./gr11.sh Gr11n_v10_forged_cleanG TypeOK,InvForgedFlipCleanG "" 'CrossMode="v10"' TrackBad=TRUE ForgePV=TRUE
./gr11.sh Gr11n_v10_forged_seg    TypeOK,InvForgedSegCovered "" 'CrossMode="v10"' TrackBad=TRUE ForgePV=TRUE
./gr11.sh Gr11n_v9cross_laterbad  InvFlipNotBlockedByLaterBad ""
./gr11.sh Gr11n_no3_cleanG    TypeOK,InvForgedFlipCleanG11 "" 'CrossMode="v11_no3"' $S 'NSet={9, 262}'
./gr11.sh Gr11n_no3_seg       TypeOK,InvForgedSegCovered "" 'CrossMode="v11_no3"' $S 'NSet={9, 262}'
./gr11.sh Gr11n_noseen_cleanG TypeOK,InvForgedFlipCleanG11 "" 'CrossMode="v11_noseen"' $S 'NSet={9, 262}'
./gr11.sh Gr11n_noseen_seg    TypeOK,InvForgedSegCovered "" 'CrossMode="v11_noseen"' $S 'NSet={9, 262}'
./gr11.sh Gr11o_v11b_seg      TypeOK,InvForgedSegCovered,InvForgedFlipCleanG11,InvForgedFlipCleanG "" 'CrossMode="v11b"' $S 'NSet={9, 262}'
# ---------------- #12 beacon pin: 4 members, threshold 3; DUE 1, SHELVE 7 (abandon at window 7), EXITMAX 5
P() { n=$1; inv=$2; shift 2; declare -A K=([NM]=4 [AdvM]='{1, 2}' [LostM]='{}' [DUE]=1 [SHELVE]=7 [EXITMAX]=5 [DS2]=8 [DEAL2]=9 [FIN2]=10 [DS3]=97 [DEAL3]=98 [FIN3]=99
   [TMAX]=12 [ShelveMode]='"v29"' [ExitMode]='"v27"' [WithholdUse]='"weight"' [AdvMaj2]=FALSE [AdvMaj3]=FALSE [Fail2]=FALSE)
  for kv in "$@"; do K[${kv%%=*}]="${kv#*=}"; done; a=(); for k in "${!K[@]}"; do a+=("$k = ${K[$k]}"); done
  ./gen11.sh CoreV11Pin "$n" "$inv" "" "${a[@]}"; }
PI=TypeOK,InvPinnedUnique,InvShelveBounded,InvRerollUnknown,InvWithholdNoSlash,InvPinExitBounded,InvHonestExitFree,InvWithholdComplete
P Pn11r_pin_base $PI 'ShelveMode="v28"'
P Pn11_pin_base $PI,InvSuccLate1
P Pn11_pin_lost $PI,InvSuccLate1 'LostM={3}' 'AdvM={1}'
R3="DS3=9 DEAL3=10 FIN3=11"
P Pn11_pin_fin_early      $PI,InvSuccLate1 DS2=1 DEAL2=2 FIN2=4 $R3
P Pn11_pin_fin_just_after $PI,InvSuccLate1 DS2=6 DEAL2=7 FIN2=8 $R3
P Pn11_R10L2_dealt_not_final $PI,InvSuccLate1 DS2=4 DEAL2=5 FIN2=8 AdvMaj2=TRUE 'AdvM={1, 2, 3}' $R3
P Pn11_advmaj_successor $PI,InvSuccLate1 AdvMaj2=TRUE AdvMaj3=TRUE 'AdvM={1, 2, 3}' $R3
P Pn11_succ_fails_carry $PI Fail2=TRUE 'AdvM={1, 2, 3}' $R3
P Pn11_deal_starts_at_abandon $PI,InvSuccLate1 DS2=7 DEAL2=8 FIN2=9 AdvMaj2=TRUE 'AdvM={1, 2, 3}' $R3
# negative
P Pn11n_v28_R10L2 TypeOK,InvRerollUnknown 'ShelveMode="v28"' DS2=4 DEAL2=5 FIN2=8 AdvMaj2=TRUE 'AdvM={1, 2, 3}'
P Pn11n_v29carry  TypeOK,InvRerollUnknown 'ShelveMode="v29carry"' Fail2=TRUE 'AdvM={1, 2, 3}' $R3
P Pn11n_v27_no_shelve TypeOK,InvShelveBounded 'ShelveMode="none"'
P Pn11n_succ_final TypeOK,InvRerollUnknown 'ShelveMode="final"' DS2=1 DEAL2=2 FIN2=4
P Pn11n_slash TypeOK,InvWithholdNoSlash 'WithholdUse="slash"'
# ---------------- #13 D2-12 hard: a forged 129 roster is not committed unless both proof systems are broken
F2="SunH=14 SunE=14 TMAX=70 SmallCap=TRUE FN={10}"
MCEXTRA='PCF == act0.f # 2
PX == ~recForged' ./d1y.sh D11_13_d212_d2open_d2cap TypeOK,PCF,PX,InvForgedNeedsD2,InvAuthHardCap,InvNoForgedRecord "" $F2 V10=ALL V11=ALL D2Closed=FALSE D2Cap=TRUE 'RForge="d212"'
MCEXTRA='PCF == act0.f # 2
PX == ~recForged' ./d1y.sh D11_13_d212_honest_d2 TypeOK,PCF,PX,InvForgedNeedsD2,InvAuthHardCap,InvRecoverNoFoundation,InvNoForgedRecord "" $F2 V10=ALL V11=ALL 'RForge="d212"' WitBreak=TRUE
MCEXTRA='PCF == act0.f # 2
PX == ~recForged' ./d1y.sh D11_13_d212_d2closed_d2cap TypeOK,PCF,InvForgedNeedsD2,InvAuthHardCap,InvRecoverNoFoundation,InvNoForgedRecord "" $F2 V10=ALL V11=ALL D2Cap=TRUE 'RForge="d212"' TMAX=49
MCEXTRA='PCF == act0.f # 2' ./d1y.sh D11n_13_d2cap_rotate_d2open PCF "" $F2 V10=ALL V11=ALL D2Closed=FALSE D2Cap=TRUE 'RForge="d2cap"'
./d1y.sh D11n_13_any_honest_d2_rotate  TypeOK,InvForgedNeedsD2 "" $F2 V10=ALL V11=ALL 'RForge="any"'
./d1y.sh D11n_13_any_honest_d2_hardcap TypeOK,InvAuthHardCap "" $F2 V10=ALL V11=ALL 'RForge="any"'
MCEXTRA='PX == ~recForged' ./d1y.sh D11n_13_any_honest_d2_piii PX "" $F2 WitBreak=TRUE V10=ALL V11=ALL 'RForge="any"'
# ---------------- C.1 #2 again: the "proposable" bound per deviation episode (devT0 = first day of the episode)
export TMO=900
C="SunH=14 SunE=14 TMAX=84 Cap129=TRUE"; FN1='FN={129}'; ISO="D2Closed=FALSE"
PE='PEp0 == (devT0 >= 0 /\ act0.f = 1 /\ now >= devT0 + TP - 1) => (slot.kind = "dev" \/ DevAny)
PEp1 == (devT0 >= 0 /\ act0.f = 1 /\ now >= devT0 + TP) => (slot.kind = "dev" \/ DevAny)
PEp2 == (devT0 >= 0 /\ act0.f = 1 /\ now >= devT0 + TP + 1) => (slot.kind = "dev" \/ DevAny)
PEp3 == (devT0 >= 0 /\ act0.f = 1 /\ now >= devT0 + TP + 2) => (slot.kind = "dev" \/ DevAny)
PNpd4 == npd <= TP + 2'
IX=TypeOK,InvDevReach,InvNoFalseDev,InvNoAdvClear,InvDeadClearSafe,TrackDev
MCEXTRA="$PE" ./d1y.sh D11_2b_ep_strict_le $IX,PEp1,InvDevProposable "" $C "$FN1" V10=ALLP V11=ALL $ISO 'ELEN={9}' DEVB=27
MCEXTRA="$PE" ./d1y.sh D11n_2b_ep_strict_le_tight TypeOK,PEp0 "" $C "$FN1" V10=ALLP V11=ALL $ISO 'ELEN={9}' DEVB=27
MCEXTRA="$PE" ./d1y.sh D11_2b_ep_strict_lt $IX,PEp2,PNpd4 "" $C "$FN1" V10=ALLP V11=ALL $ISO 'ELEN={9}' DEVB=28 'CMP="lt"'
MCEXTRA="$PE" ./d1y.sh D11n_2b_ep_strict_lt_tight TypeOK,PEp1 "" $C "$FN1" V10=ALLP V11=ALL $ISO 'ELEN={9}' DEVB=28 'CMP="lt"'
MCEXTRA="$PE" ./d1y.sh D11_2b_ep_ns_lt $IX,PEp3,PNpd4 "" $C "$FN1" V10=ALLP V11=ALL $ISO 'ELEN={9}' DEVB=29 'TS="nonstrict"' 'CMP="lt"'
MCEXTRA="$PE" ./d1y.sh D11o_2b_ep_ns_lt_p2 TypeOK,PEp2 "" $C "$FN1" V10=ALLP V11=ALL $ISO 'ELEN={9}' DEVB=29 'TS="nonstrict"' 'CMP="lt"'
MCEXTRA="$PE" ./d1y.sh D11o_2b_ns_lt_devb28 TypeOK,InvDevReach "" $C "$FN1" V10=ALLP V11=ALL $ISO 'ELEN={9}' DEVB=28 'TS="nonstrict"' 'CMP="lt"'
MCEXTRA="$PE" ./d1y.sh D11_2b_ns_lt_e79 $IX,PEp3 "" $C "$FN1" V10=ALLP V11=ALL $ISO 'ELEN={7, 9}' DEVB=29 'TS="nonstrict"' 'CMP="lt"' TMAX=63
# non-isolated (D2 window closed, P-iii may step in), the text that has to be frozen: non-strict header time, "<"
MCEXTRA="$PE" ./d1y.sh D11_2b_ns_lt_cancel_live $IX,InvNoResurrect "" $C "$FN1" V10=ALLP V11=ALL 'TS="nonstrict"' 'CMP="lt"' DEVB=29
echo "$(date +%H:%M:%S) NOTE lists/07_c2_grad_pin.sh finished" >> results.log
