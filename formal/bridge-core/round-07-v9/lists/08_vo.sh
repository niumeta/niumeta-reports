#!/bin/bash
# C.1 #4 vo capacity lemma under recovery entry, with the one-cell coupling (two re-anchors of a chain >= 21 d apart):
# C9_vo5_recover_newer of lists/07 used a P-i and a P-iii 4 days apart (not realizable) and is superseded
cd "$(dirname "$0")/.."; export TMO=420
VC() { n=$1; inv=$2; shift 2; ./gen9.sh CoreV9VetoCap "$n" "$inv" "" "Slots = 9" "VoSlots = 5" "MaxProofLag = 26" "ReanchorAt = 47" "VIM = 26" "AgedIss = 47" "VCM = 1" "WithStops = TRUE" "WithVetoes = FALSE" "$@"; }
VC C9_vo5_recover2       InvVo "RecoverOn = TRUE" "RecLo = 23" "RecHi = 25" "RecNewer = FALSE"
VC C9_vo5_recover2_newer InvVo "RecoverOn = TRUE" "RecLo = 23" "RecHi = 25" "RecNewer = TRUE"
VC C9r2_vo5_lag26_re47   InvVo "RecoverOn = FALSE" "RecLo = 23" "RecHi = 25" "RecNewer = FALSE"
echo "$(date +%H:%M:%S) NOTE lists/08_vo.sh finished" >> results.log
