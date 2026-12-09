#!/bin/bash
# N11-1 and its candidate under a VIEW (the R12-L4 runs with届长 {7, 9} are 1e8+ states in full).  VWG = VW of list 11 + the
# ghosts these properties read (bgap, bgapH, bgapE, hE, pidis, pidA); what stays hidden is still read by nothing visible.
cd 〈模型目录〉/v13; export TMO=1800
L4='SunH=14 SunE=14 V10=ALL PiUrg=TRUE D2Cap=TRUE D2NoX=TRUE'; G4='SunH=14 SunE=14 V10=ALL PiUrg=TRUE'
ND2='C13={"nodisp2"}'
PP='VWG == <<niu, exitv, vetov, act0, be, slot, rslot, wendAt, devT0, repl, mt, advClr, ripe, hT, execDead, resur, hts, hd, rb, cosDl, cosBad, osig, osdl, pcut, kcut, ps, px, pxd, bgap, bgapH, bgapE, hE, pidis, pidA>>
PPiOnTime == (slot.kind = "aged" /\ wit) => now <= slot.ready
PGap48 == bgap <= 48
PGap47 == bgap <= 47'
V='VIEW VWG'
IT=InvPiNotDisplaced,PPiOnTime,PGap48,TrackBrakeGap13,TrackPid
# validation of this VIEW on a run of list 22 that finished in full: D13_2_l4_on_t200 (6 674 744 states, gap 46)
MCEXTRA="$PP" CFGEXTRA="$V" TEXT=1 ./d1w.sh V13_2_l4_on_t200 $IT "" $L4 TMAX=200
# the text again (violations expected: N11-1a / N11-1b), then the candidate
MCEXTRA="$PP" CFGEXTRA="$V" TEXT=1 ./d1w.sh V13x_2_l4_on_e79 PGap48,TrackBrakeGap13 "" $L4 TMAX=126 'ELEN={7, 9}'
MCEXTRA="$PP" CFGEXTRA="$V" TEXT=1 ./d1w.sh V13o_2_l4_on_e79_track TrackBrakeGap13,TrackPid "" $L4 TMAX=140 'ELEN={7, 9}'
MCEXTRA="$PP" CFGEXTRA="$V" TEXT=1 ./d1w.sh V13c_2_l4_nd2_e79 $IT "" $L4 TMAX=126 'ELEN={7, 9}' "$ND2"
MCEXTRA="$PP" CFGEXTRA="$V" TEXT=1 ./d1w.sh V13c_2_l4_nd2_e79_t140 $IT "" $L4 TMAX=140 'ELEN={7, 9}' "$ND2"
MCEXTRA="$PP" CFGEXTRA="$V" TEXT=1 ./d1w.sh V13c_2_l4_nd2_adv_e79 $IT "" $L4 TMAX=126 'ELEN={7, 9}' 'HeldSig="adv"' "$ND2"
MCEXTRA="$PP" CFGEXTRA="$V" TEXT=1 ./d1w.sh V13cn_2_l4_nd2_tight47 PGap47 "" $L4 TMAX=126 'ELEN={7, 9}' "$ND2"
MCEXTRA="$PP" CFGEXTRA="$V" TEXT=1 ./d1w.sh V13c_2_l4_nd2only_e79 $IT "" $L4 TMAX=126 'ELEN={7, 9}' "$ND2" 'V13={"fbfinal", "tsmono", "c14", "a51"}'
MCEXTRA="$PP" CFGEXTRA="$V" TEXT=1 ./d1w.sh V13c_2_nox_nd2_adv_e79 $IT "" $G4 D2NoX=TRUE TMAX=126 'ELEN={7, 9}' 'HeldSig="adv"' "$ND2"
# no captured domain (honest D2 that executes), signatures submitted late by anybody, {7, 9}: text, then candidate
MCEXTRA="$PP" CFGEXTRA="$V" TEXT=1 ./d1w.sh V13x_2_gap_adv_e79_total InvBrakeGapTotal,TrackBrakeGap13 "" $G4 TMAX=105 'ELEN={7, 9}' 'HeldSig="adv"'
MCEXTRA="$PP" CFGEXTRA="$V" TEXT=1 ./d1w.sh V13o_2_gap_adv_e79_track TrackBrakeGap13,TrackPid "" $G4 TMAX=105 'ELEN={7, 9}' 'HeldSig="adv"'
MCEXTRA="$PP" CFGEXTRA="$V" TEXT=1 ./d1w.sh V13c_2_gap_adv_e79_nd2 InvPiNotDisplaced,InvBrakeGapTotal,TrackBrakeGap13,TrackPid "" $G4 TMAX=105 'ELEN={7, 9}' 'HeldSig="adv"' "$ND2"
# the candidate with a matured read that may fail (observation: displacement is then allowed, as in the text)
MCEXTRA="$PP" CFGEXTRA="$V" TEXT=1 ./d1w.sh V13c_2_l4_nd2_witbreak InvPiNotDisplaced,TrackBrakeGap13,TrackPid "" $L4 TMAX=126 WitBreak=TRUE "$ND2"
