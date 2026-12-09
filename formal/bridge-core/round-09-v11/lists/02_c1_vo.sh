#!/bin/bash
# C.1 #5 (rotate does not push out a live stop: RotGuard; ReGuard as negative control) and #8 (vo capacity, P-i / P-ii / P-iii
# all entering).  CoreV11VetoCap.  Serial.
cd "$(dirname "$0")/.."; export TMO=1800
VC() { n=$1; inv=$2; shift 2; declare -A K=([Slots]=9 [VoSlots]=5 [MaxProofLag]=26 [ReanchorAt]=47 [VIM]=26 [AgedIss]=47 [VCM]=1 [WithStops]=TRUE [WithVetoes]=FALSE
   [RecoverOn]=TRUE [RecLo]=2 [RecHi]=25 [RecNewer]=TRUE [DevOn]=TRUE [DevNewer]=FALSE [RotGuard]=TRUE [ReGuard]=FALSE [Split]=TRUE)
  for kv in "$@"; do K[${kv%%=*}]="${kv#*=}"; done; a=(); for k in "${!K[@]}"; do a+=("$k = ${K[$k]}"); done
  ./gen11.sh CoreV11VetoCap "$n" "$inv" "" "${a[@]}"; }
# negative first (short): v10 (no guard) reproduces N8-3 as "a ROTATION pushes out a live stop"
VC C11n_vo5_dev_noguard InvVoRot RotGuard=FALSE
VC C11n_vo5_dev_noguard_lag6 InvVoRot RotGuard=FALSE MaxProofLag=6
# #5 / #8 positive: the merged configuration (P-i, P-ii, P-iii enter; rotate guarded)
VC C11_vo5_dev InvVoRot,InvVoRe,InvRotateEventually,TrackRot,TrackVo
VC C11_vo5_dev_lag6  InvVoRot,InvVoRe,InvRotateEventually,TrackRot MaxProofLag=6
VC C11_vo5_dev_lag20 InvVoRot,InvVoRe,InvRotateEventually,TrackRot MaxProofLag=20
# the whole InvVo of the appendix (also the entries pushed out BY the P-ii execution itself) and voMax = 0
VC C11o_vo5_dev_invvo_all InvVo
VC C11o_vo5_dev_p2_entry InvVoDev
# does a blocked rotation leave the head aged?  (note 26: only if the P-ii value is older than 19 d)
VC C11o_vo5_dev_rotnoage InvRotNoAge
VC C11o_vo5_dev_rotnoage_lag19 InvRotNoAge,TrackRot MaxProofLag=19
# the guard never fires under rotation / P-i / P-iii entry (lemma of note 4)
MCEXTRA='PIdle == ~RotBlocked' VC C11_vo5_xsel_guard_idle PIdle,InvVo,TrackVo DevOn=FALSE
MCEXTRA='PIdle == ~RotBlocked' VC C11n_vo5_xsel_norecheck_guard PIdle DevOn=FALSE RecNewer=FALSE
VC C11n_vo5_xsel_norecheck InvVo DevOn=FALSE RecNewer=FALSE RotGuard=FALSE Split=FALSE
VC C11n_vo5_recover2 InvVo DevOn=FALSE RecNewer=FALSE RecLo=23 RotGuard=FALSE Split=FALSE
# ReGuard (the re-anchors check as well): negative control of note 26
VC C11n_vo5_reguard_devexec InvDevExec ReGuard=TRUE
VC C11o_vo5_reguard_blk InvVo,InvDevBlkShort,TrackDevBlk ReGuard=TRUE
# regression (C.1 #10 (a)): all switches off = CoreV10VetoCap C10_vo5_xsel (60 889 968 distinct states)
VC C11r_vo5_xsel InvVo,TrackVo DevOn=FALSE RotGuard=FALSE Split=FALSE
echo "$(date +%H:%M:%S) NOTE lists/02_c1_vo.sh finished" >> results.log
