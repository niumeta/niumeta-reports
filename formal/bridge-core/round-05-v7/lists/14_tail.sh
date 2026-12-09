#!/bin/bash
# tail of the queue (replaces lists/09_c4.sh and lists/10_tail.sh, which never ran; caps reduced to fit the session):
# C.1 #6 (J7b), C.2 #9 (veto, one-seat joins / leaves), deeper message-layer runs, real window counts of CoreV7Tier,
# C.4 #26 (L30), #20 - #23, then the round-2 leftovers of #24 (60 s each: bounded depths only)
cd "$(dirname "$0")/.."; export FORCE=1
TMO=420 ./batch7.sh lists/J7b2.txt
TMO=1200 ./batch7.sh lists/J7c.txt
H3='{h1, h2, h3}'; A2='{a1, a2}'; H4='{h1, h2, h3, h4}'; A3='{a1, a2, a3}'; H5='{h1, h2, h3, h4, h5}'; A4='{a1, a2, a3, a4}'
INV=TypeOK,InvNoReplay,InvNoReplayV,InvNoRejoin,InvNoHarm,InvNoStaleVoid,InvNoHoard,InvBanned,InvQuorum
export TMO=360
./ws.sh WS7_n5_t5_i3_nolag "$H3" "$A2" 2 3 seq seq $INV 5 3 2 FALSE 0 1 TRUE 1 FALSE FALSE 3
./ws.sh WS7_n7_h_t4_nolag "$H5" "$A2" 3 4 seq seq $INV 4 3 2 FALSE 0 1 TRUE
./ws.sh WS7_n7_t5_nolag "$H4" "$A3" 3 4 seq seq $INV 5 3 2 FALSE 0 1 TRUE
./ws.sh WS7_n9_s_nolag "$H5" "$A4" 3 5 seq seq $INV 3 2 1 FALSE 0 1 TRUE
ALL=InvSunsetNoExtend,InvSunsetEitherFirst,InvNoDepAfterHeight,InvTierDeterministic,InvOpenKofM,InvRunoffExitReachable,InvNoOneWay,InvNoG2Single
./tier.sh T7_k7m10_n2 $ALL TierMonotone M=10 K=7 NH=7 SUN=16 'NSet={9, 20}' HaltOK=FALSE
./tier.sh T7_k5m7_n3 $ALL TierMonotone M=7 K=5 NH=4 SUN=10 'NSet={3, 20, 262}' SkipBud=3
WINV=TypeOK,InvNoNewLever,InvBrake,InvRelease,InvOnce,InvNoReset
TMO=420 ./wd.sh W7_V7_n21_a10_h1_vl1_fine 21 8 11 10 8 24 1 1 V7 since $WINV TRUE TRUE TRUE 26 TRUE
TMO=420 ./wd.sh W7_SEQ2_n129_a64_h1_vl1_fine 129 44 65 64 44 24 1 1 SEQ2 since $WINV TRUE TRUE TRUE 26 TRUE
TMO=420 ./wd.sh W7_V7_n385_a192_h1_vl1_fine 385 129 193 192 129 24 1 1 V7 since $WINV TRUE TRUE TRUE 26 TRUE
V() { ./gen7.sh CoreV7VetoWd "V7_${7}_n${2}_a${5}_hv${6}_vl${8}$1" "$9" "" "N = $2" "T_STOP = $3" "MAJ = $4" "A = $5" "HV = $6" "Rule = \"$7\"" "VL = $8" "RelD = ${12:-3}" "Fine = ${10:-FALSE}" "Same = ${11:-TRUE}"; }
TMO=420 V _fine 129 44 65 44 44 WD 1 TypeOK,InvVetoRelease,InvVetoBrake,InvVoidDelay TRUE
TMO=420 V _fine 129 44 65 64 44 WD 1 TypeOK,InvVetoRelease,InvVetoBrake,InvVoidDelay TRUE
TMO=600 EXTRA= ./lq7.sh L30_D1_d4 InvServe GateL=FALSE Adv='"D1"' Flood=1 Delay=4
TMO=600 EXTRA= ./lq7.sh L30_D2_d2 InvServe GateL=FALSE Adv='"D2"' Flood=1
TMO=900 ./batch7.sh lists/C4a.txt
TMO=300 ./batch7.sh lists/C4a2.txt
TMO=60 ./batch7.sh lists/C4b.txt
echo "$(date +%H:%M:%S) NOTE lists/14_tail.sh finished" >> results.log
