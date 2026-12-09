#!/bin/bash
# C.2 #12 (the two large regression pairs with every newer switch off, the two large replays under the full text) and
# C.2 #11 (bounded items of TLA-11 with a larger budget), as far as the budget goes.  usage: 90_c2_11_12.sh <item>
. 〈模型目录〉/v16/defs16.sh; export TMO=2400
D='TrackDevV == IF devT0 >= 0 /\ now - devT0 > TLCGet(6) THEN TLCSet(6, now - devT0) /\ PrintT(<<"NEWDEV", now - devT0>>) ELSE TRUE
PEpL == (devT0 >= 0 /\ act0.f = 1 /\ now >= devT0 + TP + 1 + LagX) => (slot.kind = "dev" \/ DevAny)
PEp2 == (devT0 >= 0 /\ act0.f = 1 /\ now >= devT0 + TP + 1) => (slot.kind = "dev" \/ DevAny)
TrackDevTotV == IF DevTot > TLCGet(13) THEN TLCSet(13, DevTot) /\ PrintT(<<"NEWDEVTOT", DevTot>>) ELSE TRUE'
VWL="VWL == <<$VWB, lcs>>"; VWE="VWE == <<$VWB, staleW, regress, fbOld>>"
C="SunH=14 SunE=14 TMAX=84 Cap129=TRUE"; ISO="D2Closed=FALSE"
case "$1" in
 r1) ./rg16.sh D12_8b_pii_then_piii R16_D12_8b_pii_then_piii $M $O12
     echo "$(date +%H:%M:%S) NOTE $(python3 cmp16.py R16_D12_8b_pii_then_piii=D12_8b_pii_then_piii | head -1)" >> results.log ;;
 r2) ./rg16.sh D12b_6_ovh_cap_exit R16_D12b_6_ovh_cap_exit $M $O12
     echo "$(date +%H:%M:%S) NOTE $(python3 cmp16.py R16_D12b_6_ovh_cap_exit=D12b_6_ovh_cap_exit | head -1)" >> results.log ;;
 t1) ./rg16.sh D12_3b_spring_capto28_iso D16_12_spring_capto28_iso $M $O12 V13=ALL V14=ALL ;;
 t2) ./rg16.sh D12o_5_xhead_veto3_lat1_mono_ns D16_12_xhead_veto3_lat1_mono_ns $M $O12 V13=ALL V14=ALL ;;
 lag3) MCEXTRA="$VW
$D" CFGEXTRA='VIEW VW' TEXT=1 ./d1x.sh V16_11_d1cap_lag3_e9 InvDevReach,InvNoFalseDev,InvNoAdvClear,InvDeadClearSafe,PEpL,TrackDevV "" $C 'FN={129}' V10=ALLP $ISO 'ELEN={9}' LagX=3 DEVB=32 TMAX=70 ;;
 lag3t56) MCEXTRA="$VW
$D" CFGEXTRA='VIEW VW' TEXT=1 ./d1x.sh V16_11_d1cap_lag3_e9_t56 InvDevReach,InvNoFalseDev,InvNoAdvClear,InvDeadClearSafe,PEpL,TrackDevV "" $C 'FN={129}' V10=ALLP $ISO 'ELEN={9}' LagX=3 DEVB=32 TMAX=56 ;;
 spring) MCEXTRA="$VWL
$D" CFGEXTRA='VIEW VWL' TEXT=1 ./d1x.sh V16_11_spring_capto28_e79 InvDevReach,InvNoFalseDev,InvNoAdvClear,InvDeadClearSafe,InvNoResurrect,InvDevTotal,PEp2,TrackDevTotV "" $C 'FN={10, 129}' V10=ALLP $ISO DEVB=29 CapTo=28 TMAX=84 'ELEN={7, 9}' ;;
 e5) MCEXTRA="$VWE" CFGEXTRA='VIEW VWE' TEXT=1 ./d1x.sh V16_11_e5_3_e79 PC1,PC1f,InvWriteFresh,InvNoRegress "" SunH=14 SunE=14 V10=ALL SigKeep=TRUE 'XSelf="any"' E5=3 'ELEN={7, 9}' TMAX=70 ;;
 bykey) ./bk16.sh B16_11_text_bykey_id TypeOK,InvI15,InvI79,InvPendingNotSelected,TrackMargin "" 'RK={15, 16, 22, 23}' ;;
esac
