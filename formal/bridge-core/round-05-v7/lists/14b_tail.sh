#!/bin/bash
# tail of the queue (replaces lists/14_tail.sh, which never ran; caps cut once more to fit the session): C.1 #6, deeper
# message-layer runs, real window counts of CoreV7Tier, one-seat runs, C.2 #9, C.4 #26 (L30), #20 - #23.
# NOT run this round: lists/C4b.txt (16 round-2 leftovers of C.4 #24).
cd "$(dirname "$0")/.."; export FORCE=1
TMO=300 ./batch7.sh lists/J7b2.txt
TMO=600 ./batch7.sh lists/J7c.txt
H3='{h1, h2, h3}'; A2='{a1, a2}'; H4='{h1, h2, h3, h4}'; A3='{a1, a2, a3}'; H5='{h1, h2, h3, h4, h5}'; A4='{a1, a2, a3, a4}'
INV=TypeOK,InvNoReplay,InvNoReplayV,InvNoRejoin,InvNoHarm,InvNoStaleVoid,InvNoHoard,InvBanned,InvQuorum
export TMO=300
./ws.sh WS7_n5_t5_i3_nolag "$H3" "$A2" 2 3 seq seq $INV 5 3 2 FALSE 0 1 TRUE 1 FALSE FALSE 3
./ws.sh WS7_n7_t5_nolag "$H4" "$A3" 3 4 seq seq $INV 5 3 2 FALSE 0 1 TRUE
./ws.sh WS7_n9_s_nolag "$H5" "$A4" 3 5 seq seq $INV 3 2 1 FALSE 0 1 TRUE
ALL=InvSunsetNoExtend,InvSunsetEitherFirst,InvNoDepAfterHeight,InvTierDeterministic,InvOpenKofM,InvRunoffExitReachable,InvNoOneWay,InvNoG2Single
export TMO=240
./tier.sh T7_k7m10_n2 $ALL TierMonotone M=10 K=7 NH=7 SUN=16 'NSet={9, 20}' HaltOK=FALSE
./tier.sh T7_k5m7_n3 $ALL TierMonotone M=7 K=5 NH=4 SUN=10 'NSet={3, 20, 262}' SkipBud=3
WINV=TypeOK,InvNoNewLever,InvBrake,InvRelease,InvOnce,InvNoReset
TMO=120 ./wd.sh W7_V7_n21_a10_h1_vl1_fine 21 8 11 10 8 24 1 1 V7 since $WINV TRUE TRUE TRUE 26 TRUE
TMO=300 ./wd.sh W7_SEQ2_n129_a64_h1_vl1_fine 129 44 65 64 44 24 1 1 SEQ2 since $WINV TRUE TRUE TRUE 26 TRUE
V() { ./gen7.sh CoreV7VetoWd "V7_${7}_n${2}_a${5}_hv${6}_vl${8}$1" "$9" "" "N = $2" "T_STOP = $3" "MAJ = $4" "A = $5" "HV = $6" "Rule = \"$7\"" "VL = $8" "RelD = ${12:-3}" "Fine = ${10:-FALSE}" "Same = ${11:-TRUE}"; }
TMO=300 V _fine 129 44 65 44 44 WD 1 TypeOK,InvVetoRelease,InvVetoBrake,InvVoidDelay TRUE
TMO=420 EXTRA= ./lq7.sh L30_D1_d4 InvServe GateL=FALSE Adv='"D1"' Flood=1 Delay=4
TMO=420 EXTRA= ./lq7.sh L30_D2_d2 InvServe GateL=FALSE Adv='"D2"' Flood=1
TMO=480 ./batch7.sh lists/C4a.txt
head -3 lists/C4a2.txt > lists/C4a2_rm.txt; sed -n '4,6p' lists/C4a2.txt > lists/C4a2_g4.txt
TMO=120 ./batch7.sh lists/C4a2_rm.txt
TMO=240 ./batch7.sh lists/C4a2_g4.txt
echo "$(date +%H:%M:%S) NOTE lists/14b_tail.sh finished" >> results.log
