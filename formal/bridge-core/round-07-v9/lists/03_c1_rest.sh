#!/bin/bash
# C.1 #6 (re-pin: firstVoidAt, proposal <= 16 d), #7 (R8-M3 adversary-majority mixed stops), #8 (class bound 2a < n),
# #10 (regressions), C.1 #4 (vo capacity lemma under recovery entry), then joint review v9 R9-M2 / R9-M3.  Serial.
cd "$(dirname "$0")/.."; export TMO=600
# ---- #6: v9 = VoidCnt "first", PROPMAX 16; supply: one chain = 1 group / week, bank <= 4; two chains = 2 / week, bank <= 8
for vl in 0 1; do
  ./rp9.sh P9w_chain1_vl$vl      TypeOK,InvRepinLands,InvSlotFree VLAT=$vl
  ./rp9.sh P9w_chain1_vb4_vl$vl  TypeOK,InvRepinLands,InvSlotFree VLAT=$vl VB=4
  ./rp9.sh P9w_chain2_vl$vl      TypeOK,InvRepinLands,InvSlotFree VLAT=$vl VADD=2 VCAP=8
  ./rp9.sh P9w_chain2_vb8_vl$vl  TypeOK,InvRepinLands,InvSlotFree VLAT=$vl VADD=2 VCAP=8 VB=8
done
# 12 h steps (U = 2): void latency 12 h (>= the 11 h hard limit of RESUME-3)
H2='U=2' ; PDH='PD={4, 18, 32}'
./rp9.sh P9w_chain1_h12       TypeOK,InvRepinLands U=2 "$PDH" VRP=14 VLAT=1
./rp9.sh P9w_chain1_vb4_h12   TypeOK,InvRepinLands U=2 "$PDH" VRP=14 VLAT=1 VB=4
./rp9.sh P9w_chain2_h12       TypeOK,InvRepinLands U=2 "$PDH" VRP=14 VLAT=1 VADD=2 VCAP=8
./rp9.sh P9w_chain2_vb8_h12   TypeOK,InvRepinLands U=2 "$PDH" VRP=14 VLAT=1 VADD=2 VCAP=8 VB=8
# table "groups needed to keep every pin out" (fixed bank VB, no refill)
for vb in 8 12 13 14 15 16 17 18; do ./rp9.sh P9t_vl1d_vb$vb InvRepinLands VRP=0 VADD=0 VCAP=99 VLAT=1 VB=$vb; done
for vb in 16 24 28 30 32 34 36;   do ./rp9.sh P9t_vl12h_vb$vb InvRepinLands U=2 "$PDH" VRP=0 VADD=0 VCAP=99 VLAT=1 VB=$vb; done
for vb in 4 40;                   do ./rp9.sh P9t_vl0_vb$vb InvRepinLands VRP=0 VADD=0 VCAP=99 VLAT=0 VB=$vb; done
for ch in 1 2 3 4 6; do ./rp9.sh P9c_vl1d_chains$ch InvRepinLands VLAT=1 VADD=$ch VCAP=$(( 4 * ch )) VB=$(( 4 * ch )); done
for ch in 1 2 3 4 6 8; do ./rp9.sh P9c_vl12h_chains$ch InvRepinLands U=2 "$PDH" VRP=14 VLAT=1 VADD=$ch VCAP=$(( 4 * ch )) VB=$(( 4 * ch )); done
# margin: a proposal at 16 d lands by day 37 (2 d before the 39 d line), also when executed 1 or 2 d late
./rp9.sh P9m_at16_by37   InvLandsBy 'PD={16}' VB=0 VRP=0 VADD=0 LandBy=37
# negative controls: v8 count from the last void (P8w_chain2_* / P8w_chain1_vl1 / P8w_chain1_vb4_vl0); proposal at 18 d
./rp9.sh P9n_last_chain2_vl0     InvRepinLands 'VoidCnt="last"' PROPMAX=18 VADD=2 VCAP=8
./rp9.sh P9n_last_chain2_vl1     InvRepinLands 'VoidCnt="last"' PROPMAX=18 VADD=2 VCAP=8 VLAT=1
./rp9.sh P9n_last_chain1_vl1     InvRepinLands 'VoidCnt="last"' PROPMAX=18 VLAT=1
./rp9.sh P9n_last_chain1_vb4_vl0 InvRepinLands 'VoidCnt="last"' PROPMAX=18 VB=4
./rp9.sh P9r_last_chain1_vl0     InvRepinLands 'VoidCnt="last"' PROPMAX=18
./rp9.sh P9n_at18_by38   InvLandsBy 'PD={18}' PROPMAX=18 VB=0 VRP=0 VADD=0 LandBy=38
./rp9.sh P9n_at18_refused InvRepinLands 'PD={18}' VB=0 VRP=0 VADD=0
A="ExitRule=v6 KK=0 CapG=FALSE"
for at in 15 16; do ./ba9.sh B9_repin_at$at InvNoExit,InvUnbondM,InvAnchorAge $A Lucky=99 NoRelent=TRUE PoolFix=1 Repin=on RpAt=$at RpPropMax=16; done
./ba9.sh B9_repin_at16_lag1 InvNoExit,InvUnbondM $A Lucky=99 NoRelent=TRUE PoolFix=1 Repin=on RpAt=16 RpLag=1 RpPropMax=16
./ba9.sh B9_repin_at16_lag2 InvNoExit,InvUnbondM $A Lucky=99 NoRelent=TRUE PoolFix=1 Repin=on RpAt=16 RpLag=2 RpPropMax=16
./ba9.sh B9n_repin_at16_lag3 InvNoExit $A Lucky=99 NoRelent=TRUE PoolFix=1 Repin=on RpAt=16 RpLag=3 RpPropMax=16
./ba9.sh B9n_repin_at17 InvNoExit $A Lucky=99 NoRelent=TRUE PoolFix=1 Repin=on RpAt=17 RpPropMax=16
./ba9.sh B9n_repin_at18_v8 InvNoExit $A Lucky=99 NoRelent=TRUE PoolFix=1 Repin=on RpAt=18 RpPropMax=18
# ---- #8: class bound 2a < n (MDef = "strict"); negative control = the text of v8
g() { ./gen9.sh "$@"; }
CI=InvThresholds,InvPartition,InvHM,InvH,InvB,InvVoidable,InvOnceArith,InvM,InvStopVsAct,InvBrakeReach,InvBrakeReachM3
MCEXTRA='MC_NS == 7..128' g CoreV8Class2 K9_strict_7_128 $CI "" "NS <- MC_NS" 'Mode = "bft"' 'MDef = "strict"'
MCEXTRA='MC_NS == 21..385' g CoreV8Class2 K9_strict_21_385 $CI "" "NS <- MC_NS" 'Mode = "bft"' 'MDef = "strict"'
g CoreV8Class2 K9_strict_d1_129 $CI "" "NS = {129}" 'Mode = "d1"' 'MDef = "strict"'
MCEXTRA='MC_NS == 7..128' g CoreV8Class2 K9n_text_7_128 InvVoidable "" "NS <- MC_NS" 'Mode = "bft"' 'MDef = "text"'
MCEXTRA='MC_NS == 7..128' g CoreV8Class2 K9o_brakeM_strict InvBrakeReachM "" "NS <- MC_NS" 'Mode = "bft"' 'MDef = "strict"'
# ---- C.1 #4: vo capacity lemma, recovery entry (CoreV9VetoCap); regression first (6 679 958 states)
V="Slots = 9" ; VC() { n=$1; inv=$2; shift 2; ./gen9.sh CoreV9VetoCap "$n" "$inv" "" "Slots = 9" "VoSlots = 5" "MaxProofLag = 26" "ReanchorAt = 47" "VIM = 26" "AgedIss = 47" "VCM = 1" "WithStops = TRUE" "WithVetoes = FALSE" "$@"; }
VC C9r_vo5_lag26_re47   InvVo "RecoverOn = FALSE" "RecLo = 23" "RecHi = 25"
VC C9_vo5_recover       InvVo "RecoverOn = TRUE" "RecLo = 23" "RecHi = 25"
VC C9o_vo5_recover_left TrackVo "RecoverOn = TRUE" "RecLo = 23" "RecHi = 25"
# ---- #7: R8-M3, adversary majority inside a mixed stop: D1 a in [22, 43], hs = T_stop - a; D2 n = 24 / 59 alike
I2=TypeOK,InvNoNewLever2,InvBrake,InvRelease,InvOnce,InvBelow,InvNoAdvEnd,InvNoTraceless
export TMO=420
for a in 22 30 43; do hs=$(( 44 - a ))
  ./wd9.sh M9_n129_hs${hs}_a${a}_spd4      129 44 65 $a $hs 4 1 1 V7 since $I2 v8 CondMax=6
  ./wd9.sh M9_n129_hs${hs}_a${a}_spd4_fine 129 44 65 $a $hs 4 1 1 V7 since $I2 v8 CondMax=6 Fine=TRUE
  ./wd9.sh M9_n129_hs${hs}_a${a}_1h        129 44 65 $a $hs 24 1 1 V7 since $I2 v8
done
./wd9.sh M9_n24_hs4_a5_1h    24 9 13 5 4 24 1 1 V7 since $I2 v8 Fine=TRUE
./wd9.sh M9_n24_hs1_a8_1h    24 9 13 8 1 24 1 1 V7 since $I2 v8 Fine=TRUE
./wd9.sh M9_n59_hs10_a10_1h  59 20 30 10 10 24 1 1 V7 since $I2 v8
./wd9.sh M9_n59_hs1_a19_1h   59 20 30 19 1 24 1 1 V7 since $I2 v8
./wd9.sh M9_n59_hs1_a19_spd4 59 20 30 19 1 4 1 1 V7 since $I2 v8 CondMax=6
# negative control: the v7 end rule
./wd9.sh M9n_v7_n129_hs30_a14 129 44 65 14 30 24 1 1 V7 since TypeOK,InvNoAdvEnd v7
./wd9.sh M9n_v7_n129_hs22_a22 129 44 65 22 22 24 1 1 V7 since TypeOK,InvNoAdvEnd v7
./wd9.sh M9o_v8_n129_hs14_a30_any 129 44 65 30 14 4 1 1 V7 since TypeOK,InvNoAdvEndAny v8 CondMax=6
# ---- #10: regressions of round-6 closed items (same modules, v9 runner): 22 (M8b), 29 (pkRoot)
./wd9.sh M9r_v8_n129_hs30_a43      129 44 65 43 30 24 1 1 V7 since TypeOK,InvNoNewLever2,InvBrake,InvRelease,InvOnce,InvBelow,InvNoAdvEnd v8
./wd9.sh M9r_v8_n129_hs43_a64_spd4 129 44 65 64 43 4 1 1 V7 since TypeOK,InvNoNewLever2,InvBrake,InvRelease,InvOnce,InvBelow,InvNoAdvEnd v8 CondMax=6
RC='Hc = {c1, c2}'; RO='Ho = {o1}'; RN='Hn = {n1}'; RA='Ad = {a1, a2}'
r() { name="$1"; invs="$2"; shift 2; MCEXTRA='Sym == Permutations(Hc) \cup Permutations(Ad)' CFGEXTRA="SYMMETRY Sym" ./gen9.sh CoreV8Root "$name" "$invs" "" "$RC" "$RO" "$RN" "$RA" "T_STOP = 2" "MAJ = 3" "$@"; }
r R9n_v7bind_replay TypeOK,InvNoCrossReplay "BindRoot = FALSE" "KeyRoot = TRUE" "MaxFlip = 2"
r R9r_v8            TypeOK,InvNoCrossReplay,InvNoCrossHarm,InvVetoReach "BindRoot = TRUE" "KeyRoot = TRUE" "MaxFlip = 3"
# ---- joint review v9 R9-M2: STOP_JOIN needs T_stop STOP_JOIN signatures of its own; literal reading (InSetJoin = FALSE)
H3='{h1, h2, h3}'; A2='{a1, a2}'; H4='{h1, h2, h3, h4}'; A3='{a1, a2, a3}'
B9=TypeOK,InvNoReplay,InvNoReplayV,InvNoRejoin,InvNoHarm,InvNoStaleVoid,InvNoHoard,InvBanned,InvQuorumV8,InvTolerant,InvNoAdvEnd,InvJoinBound
P2=InvNoStaleVoid,InvNoHarm,InvNoReplay,InvNoReplayV,InvJoinBound,InvRelease,InvNoStaleAlpha
W() { n="$1"; inv="$2"; tmax="$3"; shift 3; ./ws9b.sh "$n" "$H3" "$A2" 2 3 "TypeOK,$inv" "$tmax" 5 2 TRUE 1 1 v9 ISSUE_W=2 "$@"; }
export TMO=600
W WS9r2_h2_b2            $P2 6 Hold=2 CondFalseMax=2
W WS9x_M2_latejoin       InvJoinReach 5 Hold=2 CondFalseMax=2 InSetJoin=FALSE 'Late={h3}'
W WS9x_M2_stranded       InvNewNotStranded 5 Hold=2 CondFalseMax=2 InSetJoin=FALSE
W WS9o_M2_latejoin_inset InvJoinReach 5 Hold=2 CondFalseMax=2 InSetJoin=TRUE 'Late={h3}'
./ws9b.sh WS9x_M2_i49_lit_n5  "$H3" "$A2" 2 3 $B9 5 3 2 FALSE 0 1 v9 TrackAdv=TRUE InSetJoin=FALSE 'Late={h3}'
./ws9b.sh WS9x_M2_i49_lit_n5b "$H3" "$A2" 2 3 $B9 5 3 2 FALSE 0 1 v9 TrackAdv=TRUE InSetJoin=FALSE
# C.1 #2 again under the literal reading (and with a late signer)
W WS9h_lit_h1_b1       $P2 6 Hold=1 CondFalseMax=1 InSetJoin=FALSE
W WS9h_lit_h2_b2       $P2 6 Hold=2 CondFalseMax=2 InSetJoin=FALSE
W WS9h_lit_late_h2_b2  $P2 6 Hold=2 CondFalseMax=2 InSetJoin=FALSE 'Late={h3}'
W WS9h_pre2_h2_b2      $P2 6 Hold=2 CondFalseMax=2 'R5="prenew"'
W WS9g_lit_h2_b3       InvNoStaleVoid 7 Hold=2 CondFalseMax=3 InSetJoin=FALSE
W WS9a_lit_h2_free     InvJoinBound,InvRelease,InvNoStaleAlpha,InvNoReplay,InvNoReplayV 6 Hold=2 InSetJoin=FALSE
W WS9a_lit_late_h2_free InvJoinBound,InvRelease,InvNoStaleAlpha,InvNoReplay,InvNoReplayV 6 Hold=2 InSetJoin=FALSE 'Late={h3}'
W WS9n_lit_noR5_h2_b2  InvNoStaleVoid 6 Hold=2 CondFalseMax=2 InSetJoin=FALSE 'R5="none"'
# ---- joint review v9 R9-M3: ADD(s) of a shard without a trust window
./gen9.sh CoreV9Add A9x_M3_add_after_end TypeOK AddKeepsGov "MAXS = 2" "NewN = {10, 129}" "EndMay = TRUE"
./gen9.sh CoreV9Add A9x_M3_add_after_end_3 TypeOK AddKeepsGov "MAXS = 3" "NewN = {10, 129}" "EndMay = TRUE"
./gen9.sh CoreV9Add A9o_M3_add_in_window TypeOK AddKeepsGov "MAXS = 3" "NewN = {10, 129}" "EndMay = FALSE"
# ---- #1 / #2 larger N, literal reading (long)
export TMO=1800
./ws9b.sh WS9_lit_n7_t4_nolag "$H4" "$A3" 3 4 $B9 4 3 2 FALSE 0 1 v9 TrackAdv=TRUE InSetJoin=FALSE
./ws9.sh  WS9_n7_t5_nolag     "$H4" "$A3" 3 4 $B9 5 3 2 FALSE 0 1 v9 TrackAdv=TRUE
echo "$(date +%H:%M:%S) NOTE lists/03_c1_rest.sh finished" >> results.log
