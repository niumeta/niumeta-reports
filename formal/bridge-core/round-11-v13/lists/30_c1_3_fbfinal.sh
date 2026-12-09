#!/bin/bash
# C.1 #3: the fallback branch waits for final (CRV-NODE-13 v13 (ii') / GBC-29 v15 (e3'); joint review v12 R12-L3).
# Scenario "the final head is a small record k, the committed head k + 1 is a 129 record that is not final yet" arises by
# itself in the fallback configurations of TLA-10 (Working may fall back and return).
cd 〈模型目录〉/v13; export TMO=1200
M=CoreV13D1Auth; O=CoreV12D1Auth
NOF='V13={"nodisp", "tsmono", "c14", "a51"}'     # the v13 text without (ii')
PB='PB25 == t0 >= 0 => now <= t0 + 25'
# ---- negative first: without (ii') the honest D2 signs the fallback for an old roster past a newer committed 129 head
./rg13.sh D12_5_xhead_fallback D13n_3_fb_off $M $O "$NOF" INV=TypeOK,InvFbNotPastHead
./rg13.sh D12_5_xhead_fallback D13o_3_fb_off_track $M $O "$NOF" INV=TypeOK,PC1,PC1f,PD2,InvRecoverReach,PB23,TrackRec
./rg13.sh D12_5a_latest_e5_1 D13n_3_fb_off_sigkeep $M $O "$NOF" INV=TypeOK,InvFbNotPastHead
# ---- positive: (ii') on
MCADD="$PB" ./rg13.sh D12_5_xhead_fallback D13_3_fb_on $M $O V13=ALL INV=TypeOK,InvFbNotPastHead,PC1,PC1f,PD2,InvWriteFresh,InvNoRegress,InvRecoverReach,PB25,TrackRec
MCADD="$PB" ./rg13.sh D12_5_xhead_fallback D13o_3_fb_on_pb23 $M $O V13=ALL INV=TypeOK,PB23
./rg13.sh D12_5_fallback_pc1f D13_3_fb_on_pc1f $M $O V13=ALL INV=TypeOK,PC1f,PC1,InvFbNotPastHead
./rg13.sh D12_5_fallback_reach D13_3_fb_on_reach $M $O V13=ALL
./rg13.sh D12_5_stay_e79 D13_3_fb_on_stay_e79 $M $O V13=ALL INV=TypeOK,InvRecoverReach,InvNoForgedBySmall,InvWriteFresh,InvNoRegress,InvFbNotPastHead,TrackRec
./rg13.sh D12_5_stay_e7 D13_3_fb_on_stay_e7 $M $O V13=ALL INV=TypeOK,InvRecoverReach,InvNoForgedBySmall,InvFbNotPastHead,TrackRec
./rg13.sh D12_5a_latest_e5_1 D13_3_fb_on_sigkeep $M $O V13=ALL INV=TypeOK,PC1,PC1f,InvWriteFresh,InvNoRegress,InvFbNotPastHead
# Working may fall back, witness chain may break, T0Stay (the A-group text configuration of round 9 / 10)
./rg13.sh D12ba_13_text D13_3_fb_on_a13_text $M $O V13=ALL
./rg13.sh D12ba_6_cell_text D13_3_fb_on_a6_cell_text $M $O V13=ALL
# ---- observation (N11-3 candidate): the registry stops (RegOut) while the final head is a small record and Working returns
# to 129: (ii') then withholds the fallback for as long as the registry is silent.  Probe: a P-iii execution after RegOut.
PX='PNoExecOut == [][~(rslot.kind = "rec" /\ rslot'"'"'.kind = "none" /\ act0'"'"' # act0 /\ act0'"'"'.n = 129 /\ now >= RegOut /\ fh.n < 129 /\ head.n = 129)]_vars'
FB='SunH=14 SunE=14 TMAX=77 V10=ALL T0Stay=TRUE'
for ro in 30 37; do
  MCEXTRA="$PX" TEXT=12 ./d1w.sh D13p_3_regout${ro}_fb_off TypeOK PNoExecOut $FB RegOut=$ro
  MCEXTRA="$PX" TEXT=1 ./d1w.sh D13o_3_regout${ro}_fb_on TypeOK PNoExecOut $FB RegOut=$ro
  MCEXTRA="$PX" TEXT=1 ./d1w.sh D13c_3_regout${ro}_fbwait TypeOK PNoExecOut $FB RegOut=$ro 'C13={"fbwait"}'
done
# candidate "fbwait" (N11-3): (ii') for TP + 1 days only - the R12-L3 window stays closed (PC1f, recovery bound)
MCADD="$PB" ./rg13.sh D12_5_xhead_fallback D13c_3_fbwait $M $O V13=ALL 'C13={"fbwait"}' INV=TypeOK,InvFbNotPastHead,PC1,PC1f,PD2,InvWriteFresh,InvNoRegress,InvRecoverReach,PB25,TrackRec
./rg13.sh D12_5a_latest_e5_1 D13c_3_fbwait_sigkeep $M $O V13=ALL 'C13={"fbwait"}' INV=TypeOK,PC1,PC1f,InvWriteFresh,InvNoRegress,InvFbNotPastHead
