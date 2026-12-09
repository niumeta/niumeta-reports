#!/bin/bash
# C.1 A #1 #2 #3 #6 #7 (CoreV10D1Auth, V10 = ALL = the v10 contract; D2 window closed unless stated).  Serial.
cd "$(dirname "$0")/.."; export TMO=900
G="SunH=14 SunE=14 TMAX=84 WitBreak=TRUE"; GW="SunH=14 SunE=14 TMAX=112"
NOSP='V10={"ord", "disp", "dead", "xsel", "d2w"}'
MONO='Mono == w'"'"' >= w'
# ---- #1 small epochs rotate only with a proof (R9-H1 / N7-2).  I-64 original form (t0 = first 129 record, no premise)
./d1x.sh D10_1_forged_small_witok TypeOK,InvRecoverReach,InvNoForgedBySmall,InvNoForgedRecord "" $GW SmallCap=TRUE 'FN={10}' V10=ALL
./d1x.sh D10_1_forged_small       TypeOK,InvRecoverReach,InvNoForgedBySmall "" $G SmallCap=TRUE 'FN={10}' V10=ALL
MCEXTRA="$MONO" CFGEXTRA='ACTION_CONSTRAINT Mono' ./d1x.sh D10_1_forged_small_mono TypeOK,InvRecoverReach,InvNoForgedBySmall,TrackRec "" $G SmallCap=TRUE 'FN={10}' V10=ALL
# I-64 with the premise "Working has stayed at 129 since t0" (T0Stay)
./d1x.sh D10_1_stay_witok TypeOK,InvRecoverReach,InvNoForgedBySmall,TrackRec "" $GW SmallCap=TRUE 'FN={10}' V10=ALL T0Stay=TRUE
./d1x.sh D10_1_stay       TypeOK,InvRecoverReach,InvNoForgedBySmall,TrackRec "" $G SmallCap=TRUE 'FN={10}' V10=ALL T0Stay=TRUE
./d1x.sh D10_1_stay_elen  TypeOK,InvRecoverReach,InvNoForgedBySmall,TrackRec "" $G SmallCap=TRUE 'FN={10}' V10=ALL T0Stay=TRUE 'ELEN={7, 8, 9}'
# negative: the v9 rotate rule (proof only for "no authority -> 129") with every other v10 rule on
./d1x.sh D10n_1_v9rotate_witok TypeOK,InvRecoverReach "" $GW SmallCap=TRUE 'FN={10}' "$NOSP" T0Stay=TRUE
./d1x.sh D10n_1_v9rotate_forged TypeOK,InvNoForgedRecord "" $GW SmallCap=TRUE 'FN={10}' "$NOSP"
# ---- #2 small -> 129 always with a matured proof (R9-H2 (a) / N7-1 (a))
PG='PG == ~(act0.f # 0 /\ act0.n = 129 /\ HasAuth /\ ~Aged /\ wendAt # -1 /\ now - wendAt > 26)'
./d1x.sh D10_2_forged129_sunset TypeOK,InvAuthHardCap,InvNoForgedBySmall "" SunH=35 SunE=35 SmallCap=TRUE V10=ALL
MCEXTRA="$PG" ./d1x.sh D10_2_forged129_grad PG,InvAuthHardCap,InvNoForgedBySmall "" SunH=84 SunE=84 GradMay=TRUE SmallCap=TRUE V10=ALL
./d1x.sh D10_2_control_honest TypeOK,InvAuthHardCap "" SunH=35 SunE=35 V10=ALL
./d1x.sh D10n_2_v9rotate_sunset TypeOK,InvAuthHardCap "" SunH=35 SunE=35 SmallCap=TRUE "$NOSP"
MCEXTRA="$PG" ./d1x.sh D10n_2_v9rotate_grad PG "" SunH=84 SunE=84 GradMay=TRUE SmallCap=TRUE "$NOSP"
# ---- #3 graduation is hard: no forged d1Boot record gets on the chain (R9-H2 (b) / N7-1 (b))
./d1x.sh D10_3_forgedboot TypeOK,InvNoForgedRecord,InvNoForgedBySmall,InvGradHardAuth,TrackOvh "" SunH=84 SunE=84 GradMay=TRUE SmallCap=TRUE 'FN={10}' V10=ALL
./d1x.sh D10_3_forgedboot_sunh TypeOK,InvNoForgedRecord,InvNoForgedBySmall,InvGradHardAuth,TrackOvh "" SunH=28 SunE=84 SmallCap=TRUE 'FN={10}' V10=ALL
MCEXTRA='PB == ovhF <= 26' ./d1x.sh D10n_3_v9rotate_forgedboot PB "" SunH=84 SunE=84 GradMay=TRUE SmallCap=TRUE 'FN={10}' "$NOSP"
# ---- #6 P-ii / P-iii displace a pending P-i (R9-M1 / N7-3)
NODISP='V10={"sp", "ord", "dead", "xsel", "d2w"}'
./d1x.sh D10_6_cell_witok TypeOK,InvRecoverReach,TrackRec "" $GW V10=ALL T0Stay=TRUE
./d1x.sh D10_6_cell_text  TypeOK,InvRecoverReach,TrackRec "" $G V10=ALL T0Stay=TRUE
MCEXTRA="$MONO" CFGEXTRA='ACTION_CONSTRAINT Mono' ./d1x.sh D10_6_cell_mono TypeOK,InvRecoverReach,TrackRec "" $G V10=ALL
./d1x.sh D10_6_cell_text_lit TypeOK,InvRecoverReach "" $G V10=ALL
./d1x.sh D10n_6_nodisp_witok TypeOK,InvRecoverReach "" $GW "$NODISP" T0Stay=TRUE
MCEXTRA="$MONO" CFGEXTRA='ACTION_CONSTRAINT Mono' ./d1x.sh D10n_6_nodisp_mono TypeOK,InvRecoverReach "" $G "$NODISP"
MCEXTRA="$MONO" CFGEXTRA='ACTION_CONSTRAINT Mono' ./d1x.sh D10n_6_pi_displaces TypeOK,InvRecoverReach "" $G V10=ALL 'Mode={"pi_disp"}'
# ---- #7 dead proposals (N7-3 variant); authority restored and lost again is inside every run with NVals = {10, 129}
NODEAD='V10={"sp", "ord", "disp", "xsel", "d2w"}'
./d1x.sh D10_7_cell_ownrec TypeOK,InvRecoverReach,InvDeadClearSafe,InvNoResurrect,InvWriteFresh,InvNoRegress "" $G V10=ALL T0Stay=TRUE
./d1x.sh D10_7_cell_ownrec_cap TypeOK,InvRecoverReach,InvDeadClearSafe,InvNoResurrect,InvWriteFresh,InvNoRegress "" $G V10=ALL T0Stay=TRUE SmallCap=TRUE 'FN={10}'
./d1x.sh D10n_7_nodead_ownrec TypeOK,InvRecoverReach "" $G "$NODEAD" T0Stay=TRUE
./d1x.sh D10n_7_dead_now TypeOK,InvNoResurrect "" $G V10=ALL 'Mode={"dead_now"}'
./d1x.sh D10n_7_dead_now_safe TypeOK,InvDeadClearSafe "" $G V10=ALL 'Mode={"dead_now"}'
echo "$(date +%H:%M:%S) NOTE lists/02_a_d1.sh finished" >> results.log
