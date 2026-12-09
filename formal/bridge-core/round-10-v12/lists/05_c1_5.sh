#!/bin/bash
# C.1 #5: P-iii execution under the v12 node rules (N9-2: no reuse, GBC-29 v14 (d)(e6); O9-3: D2 signs the FINAL head record,
# (e3); R11-L3: crvHeadFinal only under the latest final entry + (e5) deadline'' <= +1 d)
cd "$(dirname "$0")/.."; export TMO=1800
M=CoreV12D1Auth; O=CoreV11D1Auth; TX='V12=ALL D2Reuse=FALSE Mode={"d2_final"}'
PB='PB23 == t0 >= 0 => now <= t0 + 23 + (VK - vleft) * (3 + VLAT)
PB24 == t0 >= 0 => now <= t0 + 24'
# ---- negative first: reuse (N9-2); v13 reading of (e3) (O9-3); D2 signs any final 129 record
./rg12.sh D11x_3_fallback_pc1f_text D12n_5_reuse_pc1f $M $O V12=ALL 'Mode={"d2_final"}'
./rg12.sh D11o_3_veto2_lat0_bound23 D12n_5_v13e3_bound23 $M $O V12=ALL D2Reuse=FALSE
./rg12.sh D11n_3_anysig_fallback D12n_5_anysig_fallback $M $O V12=ALL 'Mode={"d2_anysig", "d2_final"}'
./rg12.sh D11n_3_noxhead_pick_oldest D12n_5_noxhead_pick_oldest $M $O 'V12={"hold12", "pgenrole"}' D2Reuse=FALSE 'Mode={"d2_final"}'
./rg12.sh D11n_3_nod2x_not_the_signed_record D12n_5_nod2x $M $O V12=ALL
# ---- positive: head = 129 (Mono), k voided vetoes; bound t0 + 23 + k (3 + void latency)
I3=TypeOK,PM1h,PC1,PD2,PB23,InvRecoverReachVeto,InvWriteFresh,InvNoRegress,TrackRec,TrackLeftH
MCADD="$PB" ./rg12.sh D11_3_xhead_mono D12_5_xhead_mono $M $O $TX INV=$I3
for k in 1 2 3; do for l in 0 1; do
  MCADD="$PB" ./rg12.sh D11_3_xhead_veto${k}_lat${l}_mono D12_5_xhead_veto${k}_lat${l}_mono $M $O $TX INV=$I3
done; done
# real-world header time (one-granule lag of the final read) on the largest of them
MCADD="$PB" ./rg12.sh D11_3_xhead_veto3_lat1_mono D12o_5_xhead_veto3_lat1_mono_ns $M $O $TX 'TS="nonstrict"' INV=TypeOK,PM1h,PC1,PD2,InvRecoverReachVeto,TrackRec
# ---- positive: Working may fall back; fallback branch with a honest D2 (PC1f now holds); {7, 9}
MCADD="$PB" ./rg12.sh D11_3_xhead_fallback D12_5_xhead_fallback $M $O $TX INV=TypeOK,PC1,PC1f,PD2,InvWriteFresh,InvNoRegress,InvRecoverReach,PB23,TrackRec
./rg12.sh D11x_3_fallback_pc1f_text D12_5_fallback_pc1f $M $O $TX INV=TypeOK,PC1f,PC1
./rg12.sh D11o_3_fallback_noreuse_reach D12_5_fallback_reach $M $O $TX
MCADD="$PB" ./rg12.sh D11c_1_d2final_stay_e79 D12_5_stay_e79 $M $O $TX INV=TypeOK,InvRecoverReach,InvNoForgedBySmall,InvWriteFresh,InvNoRegress,PB23,TrackRec
MCADD="$PB" ./rg12.sh D11a_1_stay D12_5_stay_e7 $M $O $TX INV=TypeOK,InvRecoverReach,InvNoForgedBySmall,PB23,TrackRec
# ---- (a) R11-L3: lingering execution signatures (SigKeep, deadline'' = +E5) and an older final entry
B="SunH=14 SunE=14 TMAX=84 V10=ALL SigKeep=TRUE"; XA='XSelf="any"'
TEXT=1 ./d1z.sh D12n_5a_oldfinal_pc1 TypeOK,PC1 "" $B "$XA" 'Mode={"d2_final", "oldfinal"}'
TEXT=1 ./d1z.sh D12o_5a_oldfinal_nosigkeep TypeOK,PC1 "" $B "$XA" 'Mode={"d2_final", "oldfinal"}' SigKeep=FALSE
TEXT=1 ./d1z.sh D12_5a_latest_e5_1 TypeOK,PC1,PC1f,InvWriteFresh,InvNoRegress "" $B "$XA"
TEXT=1 ./d1z.sh D12_5a_latest_e5_26 TypeOK,PC1,InvWriteFresh,InvNoRegress "" $B "$XA" E5=26
TEXT=1 ./d1z.sh D12o_5a_latest_e5_26_pc1f TypeOK,PC1f "" $B "$XA" E5=26
# ---- (b) proposal co-signatures collected with one day of latency (deadline + 3 d is not the binding limit: RPROP = 3 d is)
MCEXTRA="$PB" TEXT=1 ./d1z.sh D12_5b_plat1 TypeOK,InvRecoverReach,PB24,TrackRec "" SunH=14 SunE=14 TMAX=84 WitBreak=TRUE V10=ALL T0Stay=TRUE PLAT=1
MCEXTRA="$PB" TEXT=1 ./d1z.sh D12o_5b_plat1_23 TypeOK,PB23 "" SunH=14 SunE=14 TMAX=84 WitBreak=TRUE V10=ALL T0Stay=TRUE PLAT=1
