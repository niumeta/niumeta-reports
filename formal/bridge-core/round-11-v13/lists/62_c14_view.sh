#!/bin/bash
# CRV-NODE-14 v13 (honest submitter, HeldSig hon) under the VIEW VWG: the two full-graph runs of list 60 with届长 {7, 9}
# and horizon 126 (put on .skip there) - positive (c14 on) and the measurement of the mutation (c14 off).
cd 〈模型目录〉/v13; export TMO=1800
G4='SunH=14 SunE=14 V10=ALL PiUrg=TRUE D2NoX=TRUE'
NC14='V13={"nodisp", "fbfinal", "tsmono", "a51"}'
PP='VWG == <<niu, exitv, vetov, act0, be, slot, rslot, wendAt, devT0, repl, mt, advClr, ripe, hT, execDead, resur, hts, hd, rb, cosDl, cosBad, osig, osdl, pcut, kcut, ps, px, pxd, bgap, bgapH, bgapE, hE, pidis, pidA>>'
V='VIEW VWG'
MCEXTRA="$PP" CFGEXTRA="$V" TEXT=1 ./d1w.sh V13_6_c14_on InvPiNotDisplaced,TrackBrakeGap13,TrackPid "" $G4 TMAX=126 'ELEN={7, 9}' 'HeldSig="hon"'
MCEXTRA="$PP" CFGEXTRA="$V" TEXT=1 ./d1w.sh V13n_6_c14_off_track TrackBrakeGap13,TrackPid "" $G4 "$NC14" TMAX=126 'ELEN={7, 9}' 'HeldSig="hon"'
