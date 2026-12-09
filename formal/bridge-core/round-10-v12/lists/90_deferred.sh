#!/bin/bash
# the long low-priority runs deferred by .skip (same commands as in lists/02, 06, 08), in order of priority
cd "$(dirname "$0")/.."; export NOSKIP=1 TMO=3600
VC() { n=$1; inv=$2; shift 2; declare -A K=([Slots]=9 [VoSlots]=5 [MaxProofLag]=26 [ReanchorAt]=47 [VIM]=26 [AgedIss]=47 [VCM]=1 [WithStops]=TRUE [WithVetoes]=FALSE
   [RecoverOn]=TRUE [RecLo]=2 [RecHi]=25 [RecNewer]=TRUE [DevOn]=TRUE [DevNewer]=FALSE [RotGuard]=TRUE [ReGuard]=FALSE [Split]=TRUE)
  for kv in "$@"; do K[${kv%%=*}]="${kv#*=}"; done; a=(); for k in "${!K[@]}"; do a+=("$k = ${K[$k]}"); done
  ./gen12.sh CoreV12VetoCap "$n" "$inv" "" "${a[@]}"; }
C="SunH=14 SunE=14 TMAX=84 Cap129=TRUE"; FN1='FN={129}'; ISO="D2Closed=FALSE"; M=CoreV12D1Auth; O=CoreV11D1Auth
PE='PEp2 == (devT0 >= 0 /\ act0.f = 1 /\ now >= devT0 + TP + 1) => (slot.kind = "dev" \/ DevAny)'
I2=TypeOK,InvDevReach,InvNoFalseDev,InvNoAdvClear,InvDeadClearSafe,InvNoResurrect,PEp2,TrackDev
case "${1:-all}" in
 a|all) VC C12_vo5_dev InvVoRot,InvVoRe,InvRotateEventually,TrackRot,TrackVo ;;&
 b|all) MCEXTRA="$PE" TEXT=1 ./d1z.sh D12_1b_ns_lt_e79  $I2 "" $C "$FN1" V10=ALLP $ISO 'ELEN={7, 9}' DEVB=29
        MCEXTRA="$PE" TEXT=1 ./d1z.sh D12_1b_ns_lt_e789 $I2 "" $C "$FN1" V10=ALLP $ISO 'ELEN={7, 8, 9}' DEVB=29 TMAX=70 ;;&
 c|all) export TMO=1800
        ./rg12.sh D11a_1_stay_e79 D12b_a_1_stay_e79 $M $O V12=ALL
        # the three large non-isolated runs (round 9: not finished in 1 200 - 1 800 s) are NOT repeated: see lists/17
        ;;&
 d|all) TMO=2400; VC C12r_vo5_xsel InvVo,TrackVo DevOn=FALSE RotGuard=FALSE Split=FALSE
        VC C12_vo5_dev_lag6  InvVoRot,InvVoRe,InvRotateEventually,TrackRot MaxProofLag=6
        VC C12_vo5_dev_lag20 InvVoRot,InvVoRe,InvRotateEventually,InvRotNoAge,TrackRot MaxProofLag=20 ;;
esac
