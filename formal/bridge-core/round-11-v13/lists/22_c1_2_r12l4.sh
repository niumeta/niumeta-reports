#!/bin/bash
# C.1 #2, the R12-L4 scenario: a captured D2 co-signs P-iii proposals (with the honest self-proof of the new 129 epoch) and
# never gives the execution co-signature (D2NoX); after the expiry the P-i is proposed (PiUrg) and the D2 comes back with a
# newer record.  Matured read usable (WitBreak FALSE) / not always usable (WitBreak TRUE).  HeldSig "adv": the proposal
# signatures given under the node rules of that moment are submitted later (as long as the contract accepts them).
# Also: C.6 #3 (the honest D2 gives its execution co-signature XLAT days late).
cd 〈模型目录〉/v13; export TMO=1500
L4='SunH=14 SunE=14 V10=ALL PiUrg=TRUE D2Cap=TRUE D2NoX=TRUE'
NOD='V13={"fbfinal", "tsmono", "c14", "a51"}'
PP='PPiOnTime == (slot.kind = "aged" /\ wit) => now <= slot.ready
PGap48 == bgap <= 48
PGap18 == bgap <= 18'
IT=TypeOK,TrackBrakeGap13,TrackPid
# ---- negative first: without (d) the P-i is displaced again and again; the gap grows with the horizon
MCEXTRA="$PP" TEXT=1 ./d1w.sh D13n_2_l4_off TypeOK,InvPiNotDisplaced "" $L4 "$NOD" TMAX=140
MCEXTRA="$PP" TEXT=1 ./d1w.sh D13n_2_l4_off_track_t140 $IT "" $L4 "$NOD" TMAX=140
MCEXTRA="$PP" TEXT=1 ./d1w.sh D13n_2_l4_off_track_t200 $IT "" $L4 "$NOD" TMAX=200
# ---- positive: the v13 text, sign and submit in one step (the reading of the text)
MCEXTRA="$PP" TEXT=1 ./d1w.sh D13_2_l4_on $IT,InvPiNotDisplaced,PPiOnTime,PGap48 "" $L4 TMAX=140
MCEXTRA="$PP" TEXT=1 ./d1w.sh D13_2_l4_on_t200 $IT,InvPiNotDisplaced,PPiOnTime,PGap48 "" $L4 TMAX=200
MCEXTRA="$PP" TEXT=1 ./d1w.sh D13_2_l4_on_e79 $IT,InvPiNotDisplaced,PPiOnTime,PGap48 "" $L4 TMAX=126 'ELEN={7, 9}'
MCEXTRA="$PP" TEXT=1 ./d1w.sh D13_2_l4_on_witbreak $IT,InvPiNotDisplaced "" $L4 TMAX=140 WitBreak=TRUE
# ---- the signatures are given first and submitted later (HeldSig adv)
MCEXTRA="$PP" TEXT=1 ./d1w.sh D13_2_l4_on_adv $IT,InvPiNotDisplaced,PPiOnTime,PGap48 "" $L4 TMAX=140 'HeldSig="adv"'
MCEXTRA="$PP" TEXT=1 ./d1w.sh D13_2_l4_on_adv_e79 $IT,InvPiNotDisplaced,PPiOnTime,PGap48 "" $L4 TMAX=126 'ELEN={7, 9}' 'HeldSig="adv"'
MCEXTRA="$PP" TEXT=1 ./d1w.sh D13o_2_l4_on_adv_e79_track $IT "" $L4 TMAX=126 'ELEN={7, 9}' 'HeldSig="adv"'
# no captured domain at all: honest D2, somebody submits held signatures late
G4='SunH=14 SunE=14 V10=ALL PiUrg=TRUE'
MCEXTRA="$PP" TEXT=1 ./d1w.sh D13_2_gap_adv $IT,InvPiNotDisplaced,InvBrakeGapTotal "" $G4 TMAX=120 'HeldSig="adv"'
MCEXTRA="$PP" TEXT=1 ./d1w.sh D13_2_gap_adv_e79 $IT,InvPiNotDisplaced,InvBrakeGapTotal "" $G4 TMAX=84 'ELEN={7, 9}' 'HeldSig="adv"'
# the same race with a honest D2 whose execution co-signature never comes (D2NoX without a captured D2): proposals run into expiry
MCEXTRA="$PP" TEXT=1 ./d1w.sh D13_2_nox_adv_e79 $IT,InvPiNotDisplaced,PGap48 "" $G4 D2NoX=TRUE TMAX=126 'ELEN={7, 9}' 'HeldSig="adv"'
MCEXTRA="$PP" TEXT=1 ./d1w.sh D13o_2_nox_adv_e79_track $IT "" $G4 D2NoX=TRUE TMAX=126 'ELEN={7, 9}' 'HeldSig="adv"'
MCEXTRA="$PP" TEXT=1 ./d1w.sh D13o_2_nox_atomic_e79_track $IT "" $G4 D2NoX=TRUE TMAX=126 'ELEN={7, 9}'
# ---- C.6 #3: the honest D2's execution co-signature comes XLAT days after readyAt (no veto, no captured domain)
for x in 1 2 3; do MCEXTRA="$PP" TEXT=1 ./d1w.sh D13o_2_xlat$x $IT,InvPiNotDisplaced "" $G4 TMAX=140 XLAT=$x; done
