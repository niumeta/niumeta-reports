#!/bin/bash
# C.1 #3 again under the header time of the v13 text (TS nonstrict, CMP lt).  The TLA-10 run D12_5_xhead_fallback replayed in
# list 30 is a round-9 configuration with TS = strict: there the final read never lags and - with 7-day epochs - the 129
# head committed 2 days before readyAt is final on that very day, so the R12-L3 situation does not arise (D13n_3_fb_off
# holds).  With the one-granule lag of the final read it does.
cd 〈模型目录〉/v13; export TMO=1200
M=CoreV13D1Auth; O=CoreV12D1Auth; NS1=TS=\"nonstrict\"; NS2=CMP=\"lt\"
NOF="V13={\"nodisp\", \"tsmono\", \"c14\", \"a51\"}"
PB="PB25 == t0 >= 0 => now <= t0 + 25
PB26 == t0 >= 0 => now <= t0 + 26"
./rg13.sh D12_5_xhead_fallback D13n_3_fb_off_ns $M $O "$NOF" $NS1 $NS2 INV=TypeOK,InvFbNotPastHead
./rg13.sh D12_5_xhead_fallback D13o_3_fb_off_ns_track $M $O "$NOF" $NS1 $NS2 INV=TypeOK,PC1,PC1f,PD2,InvRecoverReach,TrackRec
MCADD="$PB" ./rg13.sh D12_5_xhead_fallback D13_3_fb_on_ns $M $O V13=ALL $NS1 $NS2 INV=TypeOK,InvFbNotPastHead,PC1,PC1f,PD2,InvWriteFresh,InvNoRegress,PB26,TrackRec
MCADD="$PB" ./rg13.sh D12_5_xhead_fallback D13o_3_fb_on_ns_pb23 $M $O V13=ALL $NS1 $NS2 INV=TypeOK,PB23
MCADD="$PB" ./rg13.sh D12_5_xhead_fallback D13o_3_fb_on_ns_pb25 $M $O V13=ALL $NS1 $NS2 INV=TypeOK,PB25
./rg13.sh D12_5_stay_e79 D13n_3_fb_off_stay_e79_ns $M $O "$NOF" $NS1 $NS2 INV=TypeOK,InvFbNotPastHead
MCADD="PB26 == t0 >= 0 => now <= t0 + 26" ./rg13.sh D12_5_stay_e79 D13_3_fb_on_stay_e79_ns $M $O V13=ALL $NS1 $NS2 INV=TypeOK,InvFbNotPastHead,InvNoForgedBySmall,InvWriteFresh,InvNoRegress,PB26,TrackRec
MCADD="PB26 == t0 >= 0 => now <= t0 + 26" ./rg13.sh D12_5_stay_e79 D13o_3_fb_off_stay_e79_ns_track $M $O "$NOF" $NS1 $NS2 INV=TypeOK,PB26,TrackRec
