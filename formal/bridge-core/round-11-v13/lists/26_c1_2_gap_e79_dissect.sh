#!/bin/bash
# Follow-up of V13x_2_gap_adv_e79_total (list 24b): under the v13 text InvBrakeGapTotal (<= 18 d) is violated with届长 {7, 9}
# and NO captured domain - the trace uses no late submission at all: on the day the held-then-expired P-iii leaves the cell
# a fresh 129 record is final, the honest side proposes a P-iii (no P-i is in the cell yet, (d) does not apply), and at
# readyAt (ii') makes the D2 wait for the next 129 head to become final.  Dissection (VIEW VWG, G4 of TLA-10, horizon 105):
cd 〈模型目录〉/v13; export TMO=1800
G4='SunH=14 SunE=14 V10=ALL PiUrg=TRUE TMAX=105'; E='ELEN={7, 9}'
PP='VWG == <<niu, exitv, vetov, act0, be, slot, rslot, wendAt, devT0, repl, mt, advClr, ripe, hT, execDead, resur, hts, hd, rb, cosDl, cosBad, osig, osdl, pcut, kcut, ps, px, pxd, bgap, bgapH, bgapE, hE, pidis, pidA>>
PGap19 == bgap <= 19
PGap20 == bgap <= 20
PGap21 == bgap <= 21'
V='VIEW VWG'
# the text, sign and submit in one step: violated?  how large?
MCEXTRA="$PP" CFGEXTRA="$V" TEXT=1 ./d1w.sh V13x_2_gap_e79_text InvBrakeGapTotal "" $G4 "$E"
MCEXTRA="$PP" CFGEXTRA="$V" TEXT=1 ./d1w.sh V13o_2_gap_e79_text_track InvPiNotDisplaced,PGap21,TrackBrakeGap13,TrackPid "" $G4 "$E"
# the text without (ii'): the round-10 candidate result (18 d) again?
MCEXTRA="$PP" CFGEXTRA="$V" TEXT=1 ./d1w.sh V13o_2_gap_e79_nofbfinal InvPiNotDisplaced,InvBrakeGapTotal,TrackBrakeGap13 "" $G4 "$E" 'V13={"nodisp", "tsmono", "c14", "a51"}'
# candidates: nodisp2 (the chain is aged => P-i only); fbwait; both
MCEXTRA="$PP" CFGEXTRA="$V" TEXT=1 ./d1w.sh V13c_2_gap_e79_nd2 InvPiNotDisplaced,InvBrakeGapTotal,TrackBrakeGap13 "" $G4 "$E" 'C13={"nodisp2"}'
MCEXTRA="$PP" CFGEXTRA="$V" TEXT=1 ./d1w.sh V13c_2_gap_e79_fbwait InvPiNotDisplaced,PGap21,TrackBrakeGap13 "" $G4 "$E" 'C13={"fbwait"}'
# late submission by anybody (HeldSig adv), text: measurement; candidate nodisp2 is V13c_2_gap_adv_e79_nd2 of list 24b
MCEXTRA="$PP" CFGEXTRA="$V" TEXT=1 ./d1w.sh V13o_2_gap_adv_e79_track TrackBrakeGap13,TrackPid "" $G4 "$E" 'HeldSig="adv"'
