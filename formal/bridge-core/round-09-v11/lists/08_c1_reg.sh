#!/bin/bash
# W108r.  C.1 #10: (a) V11 = {} against the final round-8 module, pairwise (distinct states of TLA-8 R8-7);
# (b) V11 = ALL: the representative configurations of TLA-8 A #1, #2, #3, #6, #11, #12, #13 again, and the round-8
# negative controls under V11 = ALL.  (#10 of round 8 = lists/03, #14 = lists/04 #6.)  Serial.
cd "$(dirname "$0")/.."; export TMO=900
G="SunH=14 SunE=14 TMAX=84 WitBreak=TRUE"; GW="SunH=14 SunE=14 TMAX=112"; GX="SunH=14 SunE=14 TMAX=84 ExitMay=TRUE"
I3=TypeOK,InvAuthBound,InvNoReEnable,InvChainAlive,InvNoTransientEnd,InvNoPostEndSmallTo129,InvAuthHardCap,InvNoForgedBySmall,InvGradHardAuth
R13=TypeOK,InvRecoverReach,InvRecoverTwoDomain,InvRecoverNoDisplace,InvRecoverNoFoundation,InvDeadClearSafe,InvNoResurrect,InvWriteFresh,InvNoRegress,TrackRec
PG='PG == ~(act0.f # 0 /\ act0.n = 129 /\ HasAuth /\ ~Aged /\ wendAt # -1 /\ now - wendAt > 26)'
MONO='Mono == w'"'"' >= w'
# ---- (a) pairs: d1x = CoreV10D1Auth (round 8 final), d1y = CoreV11D1Auth with V11 = {}
for m in x y; do
  ./d1$m.sh D11${m}_12_h28_e35_a  $I3 BootLatch SunH=28 SunE=35 TMAX=70 'NVals={6, 10, 129}' V10=ALL
  ./d1$m.sh D11${m}_12_h35_e35_b  $I3 BootLatch SunH=35 SunE=35 TMAX=70 'NVals={7, 128, 129}' V10=ALL
  ./d1$m.sh D11${m}_12_h28_e56_cap $I3 BootLatch SunH=28 SunE=56 TMAX=70 SmallCap=TRUE V10=ALL
  ./d1$m.sh D11${m}_13_text $R13 "" $G V10=ALL T0Stay=TRUE
  ./d1$m.sh D11${m}_14_ovh_cap TypeOK,TrackOvh,InvGradHardAuth,InvNoForgedBySmall "" SunH=15 SunE=70 V10=ALL SmallCap=TRUE 'FN={10}'
done
# ---- (b) V11 = ALL
A="V10=ALL V11=ALL"
./d1y.sh D11a_1_stay_witok TypeOK,InvRecoverReach,InvNoForgedBySmall,TrackRec "" $GW SmallCap=TRUE 'FN={10}' $A T0Stay=TRUE
./d1y.sh D11a_1_stay       TypeOK,InvRecoverReach,InvNoForgedBySmall,TrackRec "" $G SmallCap=TRUE 'FN={10}' $A T0Stay=TRUE
./d1y.sh D11a_1_stay_e79   TypeOK,InvRecoverReach,InvNoForgedBySmall,InvWriteFresh,InvNoRegress,TrackRec "" SunH=14 SunE=14 TMAX=70 SmallCap=TRUE 'FN={10}' $A T0Stay=TRUE 'ELEN={7, 9}'
./d1y.sh D11a_2_forged129_sunset TypeOK,InvAuthHardCap,InvNoForgedBySmall "" SunH=35 SunE=35 SmallCap=TRUE $A
MCEXTRA="$PG" ./d1y.sh D11a_2_forged129_grad PG,InvAuthHardCap,InvNoForgedBySmall "" SunH=84 SunE=84 GradMay=TRUE SmallCap=TRUE $A
./d1y.sh D11a_3_forgedboot_sunh TypeOK,InvNoForgedRecord,InvNoForgedBySmall,InvGradHardAuth,TrackOvh "" SunH=28 SunE=84 SmallCap=TRUE 'FN={10}' $A
./d1y.sh D11a_3_forgedboot TypeOK,InvNoForgedRecord,InvNoForgedBySmall,InvGradHardAuth,TrackOvh "" SunH=84 SunE=84 GradMay=TRUE SmallCap=TRUE 'FN={10}' $A
./d1y.sh D11a_6_cell_witok TypeOK,InvRecoverReach,TrackRec "" $GW $A T0Stay=TRUE
./d1y.sh D11a_6_cell_text  TypeOK,InvRecoverReach,TrackRec "" $G $A T0Stay=TRUE
MCEXTRA="$MONO" CFGEXTRA='ACTION_CONSTRAINT Mono' ./d1y.sh D11a_6_cell_mono TypeOK,InvRecoverReach,TrackRec "" $G $A
FB="SunH=14 SunE=14 TMAX=49 SmallCap=TRUE FN={10}"
./d1y.sh D11a_11b_d2open_nofoundation TypeOK,InvRecoverNoFoundation,InvRecoverTwoDomain "" $FB $A D2Closed=FALSE D2Cap=TRUE 'RForge="d2cap"'
./d1y.sh D11a_11b_d2closed_d2cap TypeOK,InvRecoverNoFoundation,InvRecoverTwoDomain "" $FB $A D2Cap=TRUE 'RForge="d2cap"'
./d1y.sh D11a_11_d2closed_twodomain TypeOK,InvRecoverNoFoundation,InvRecoverTwoDomain "" $G $A RegBug=TRUE T0Stay=TRUE
./d1y.sh D11a_12_h28_e35_a  $I3 BootLatch SunH=28 SunE=35 TMAX=70 'NVals={6, 10, 129}' $A
./d1y.sh D11a_12_h35_e35_b  $I3 BootLatch SunH=35 SunE=35 TMAX=70 'NVals={7, 128, 129}' $A
./d1y.sh D11a_12_h42_e35_a  $I3 BootLatch SunH=42 SunE=35 TMAX=70 'NVals={6, 10, 129}' $A
./d1y.sh D11a_12_h28_e56_cap $I3 BootLatch SunH=28 SunE=56 TMAX=70 SmallCap=TRUE $A
./d1y.sh D11a_12_h35_e35_grad_cap $I3 BootLatch SunH=35 SunE=35 TMAX=70 GradMay=TRUE SmallCap=TRUE $A
./d1y.sh D11a_12_h35_e35_grad_b $I3 BootLatch SunH=35 SunE=35 TMAX=70 'NVals={7, 128, 129}' GradMay=TRUE $A
./d1y.sh D11a_13_text $R13 "" $G $A T0Stay=TRUE
./d1y.sh D11a_13_exit $R13 "" $GX $A T0Stay=TRUE
./d1y.sh D11a_13_cap  $R13 "" $G $A T0Stay=TRUE SmallCap=TRUE 'FN={10}'
./d1y.sh D11a_13_coop_fast TypeOK,InvRecoverFast,InvRecoverReach "" SunH=14 SunE=14 TMAX=84 Coop=TRUE $A
./d1y.sh D11a_13_regbug_d2honest TypeOK,InvRecoverTwoDomain,InvRecoverReach "" $G $A T0Stay=TRUE RegBug=TRUE
./d1y.sh D11a_13_text_e79 TypeOK,InvRecoverReach,InvDeadClearSafe,InvNoResurrect,InvWriteFresh,InvNoRegress,TrackRec "" SunH=14 SunE=14 TMAX=70 WitBreak=TRUE $A T0Stay=TRUE 'ELEN={7, 9}'
# ---- round-8 negative controls under V11 = ALL
NOSP='V10={"ord", "disp", "dead", "xsel", "d2w"}'; NODISP='V10={"sp", "ord", "dead", "xsel", "d2w"}'; NOD2W='V10={"sp", "ord", "disp", "dead", "xsel"}'
./d1y.sh D11an_1_v9rotate_witok TypeOK,InvRecoverReach "" $GW SmallCap=TRUE 'FN={10}' "$NOSP" V11=ALL T0Stay=TRUE
./d1y.sh D11an_1_v9rotate_forged TypeOK,InvNoForgedRecord "" $GW SmallCap=TRUE 'FN={10}' "$NOSP" V11=ALL
./d1y.sh D11an_2_v9rotate_sunset TypeOK,InvAuthHardCap "" SunH=35 SunE=35 SmallCap=TRUE "$NOSP" V11=ALL
MCEXTRA='PB == ovhF = 0' ./d1y.sh D11an_3_v9rotate_forgedboot PB "" SunH=84 SunE=84 GradMay=TRUE SmallCap=TRUE 'FN={10}' "$NOSP" V11=ALL
MCEXTRA="$MONO" CFGEXTRA='ACTION_CONSTRAINT Mono' ./d1y.sh D11an_6_nodisp_mono TypeOK,InvRecoverReach "" $G "$NODISP" V11=ALL
MCEXTRA="$MONO" CFGEXTRA='ACTION_CONSTRAINT Mono' ./d1y.sh D11an_6_pi_displaces TypeOK,InvRecoverReach "" $G $A 'Mode={"pi_disp"}'
F="SunH=14 SunE=14 TMAX=70 SmallCap=TRUE FN={10} WitBreak=TRUE"
./d1y.sh D11an_11_nod2w_foundation TypeOK,InvRecoverNoFoundation "" $F "$NOD2W" V11=ALL D2Closed=FALSE D2Cap=TRUE 'RForge="d2cap"'
./d1y.sh D11an_12_nodl TypeOK,InvAuthBound "" SunH=35 SunE=35 SmallCap=TRUE 'Mode={"nodl"}' $A
./d1y.sh D11an_12_nolatch TypeOK,InvNoReEnable "" SunH=28 SunE=56 Cap129=TRUE 'FN={10}' 'Mode={"nolatch"}' $A
./d1y.sh D11an_13_rec_nod2   TypeOK,InvRecoverTwoDomain "" $G $A RegBug=TRUE 'Mode={"rec_nod2"}'
./d1y.sh D11an_13_rec_noself TypeOK,InvRecoverTwoDomain "" $G $A SelfOn=FALSE 'Mode={"rec_noself"}'
./d1y.sh D11an_13_rule4      TypeOK,InvRecoverReach "" $GX $A T0Stay=TRUE 'Mode={"rule4"}'
./d1y.sh D11an_13_rec_matured TypeOK,InvRecoverReach "" $G $A T0Stay=TRUE 'Mode={"rec_matured"}'
./d1y.sh D11an_13_rec_displace_inwindow TypeOK,InvRecoverNoDisplace "" SunH=70 SunE=70 TMAX=84 $A 'Mode={"rec_displace"}'
echo "$(date +%H:%M:%S) NOTE lists/08_c1_reg.sh finished" >> results.log
