#!/bin/bash
# C.1 #7 ((A') boundary), #8 ("<" x hold x springboard merged), #9 (vo capacity; D1-side stop over-approximation)
cd "$(dirname "$0")/.."; export TMO=1800
M=CoreV12D1Auth; O=CoreV11D1Auth; TX='V12=ALL D2Reuse=FALSE Mode={"d2_final"}'
# ---- #7
A7="SunH=70 SunE=70 TMAX=77 V10=ALL RegOut=10 SmallCap=TRUE FN={10} CosOn=TRUE"
TEXT=1 ./d1z.sh D12n_7_cos_noage TypeOK,InvPiiCosignAge "" $A7 'Mode={"d2_final", "pii_cos_noage"}'
TEXT=1 ./d1z.sh D12_7_cos TypeOK,InvPiiCosignAge,InvGradHardAuth,InvNoForgedBySmall "" $A7
TEXT=1 ./d1z.sh D12o_7_approve_old_reachable ProbeApproveOld "" $A7
# ---- #8: P-ii then P-iii in one cell (round-9 D11_9_pii_then_piii), v12 text, real-world header time
I8=TypeOK,InvDeadClearSafe,InvNoResurrect,InvNoAdvClear,InvDevReach,InvNoFalseDev,InvHeldWitness12,InvBrakeGapBounded,TrackDev,TrackBrakeGap
P8="SunH=14 SunE=14 TMAX=77 Cap129=TRUE V10=ALLP DEVB=29"
TEXT=1 ./d1z.sh D12n_8_v11_heldwitness TypeOK,InvHeldWitness12 "" $P8 'FN={10, 129}' 'V12={}'
TEXT=1 ./d1z.sh D12_8_pii_then_piii $I8 "" $P8 'FN={10, 129}'
D2C='Role="D2" NVals={24} FN={24} SunH=999 SunE=999 V10=ALLP SmallCap=TRUE'
TEXT=1 ./d1z.sh D12n_8_d2_v11 TypeOK,InvNoAdvClear "" $D2C TMAX=77 DEVB=29 'V12={}'
TEXT=1 ./d1z.sh D12_8_d2_pii_pi TypeOK,InvDeadClearSafe,InvNoAdvClear,InvDevReach,InvNoFalseDev,TrackDev "" $D2C TMAX=77 DEVB=29 PiUrg=TRUE
# ---- #9: D1 side, over-approximated stops (every rotate may be reverted for 7 d at any time)
C="SunH=14 SunE=14 Cap129=TRUE"; FN1='FN={129}'; ISO="D2Closed=FALSE"
I9=TypeOK,InvDevReach,InvNoAdvClear,InvDeadClearSafe,InvNoFalseDev,TrackDev
TEXT=1 ./d1z.sh D12_9_nostop_t63 $I9 "" $C "$FN1" V10=ALLP $ISO DEVB=29 TMAX=63
TEXT=1 ./d1z.sh D12_9_stop_t63   $I9 "" $C "$FN1" V10=ALLP $ISO DEVB=29 TMAX=63 StopOn=TRUE
TEXT=1 ./d1z.sh D12_9_stop_fn_t63 $I9 "" $C 'FN={10, 129}' V10=ALLP DEVB=29 TMAX=63 StopOn=TRUE
# ---- #9: CoreV12VetoCap (= CoreV11VetoCap), P-i / P-ii / P-iii entering, rotate guarded
VC() { n=$1; inv=$2; shift 2; declare -A K=([Slots]=9 [VoSlots]=5 [MaxProofLag]=26 [ReanchorAt]=47 [VIM]=26 [AgedIss]=47 [VCM]=1 [WithStops]=TRUE [WithVetoes]=FALSE
   [RecoverOn]=TRUE [RecLo]=2 [RecHi]=25 [RecNewer]=TRUE [DevOn]=TRUE [DevNewer]=FALSE [RotGuard]=TRUE [ReGuard]=FALSE [Split]=TRUE)
  for kv in "$@"; do K[${kv%%=*}]="${kv#*=}"; done; a=(); for k in "${!K[@]}"; do a+=("$k = ${K[$k]}"); done
  ./gen12.sh CoreV12VetoCap "$n" "$inv" "" "${a[@]}"; }
VC C12n_vo5_dev_noguard InvVoRot RotGuard=FALSE
VC C12n_vo5_reguard_devexec InvDevExec ReGuard=TRUE
VC C12o_vo5_dev_invvo_all InvVo
export TMO=2400
VC C12r_vo5_xsel InvVo,TrackVo DevOn=FALSE RotGuard=FALSE Split=FALSE
VC C12_vo5_dev_lag6  InvVoRot,InvVoRe,InvRotateEventually,TrackRot MaxProofLag=6
VC C12_vo5_dev_lag20 InvVoRot,InvVoRe,InvRotateEventually,InvRotNoAge,TrackRot MaxProofLag=20
export TMO=3600
VC C12_vo5_dev InvVoRot,InvVoRe,InvRotateEventually,TrackRot,TrackVo
