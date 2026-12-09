#!/bin/bash
# tail of the queue: deeper message-layer runs (C.1 #1, N = 7 / 9, three instances) and the real window counts of CoreV7Tier (capped)
cd "$(dirname "$0")/.."; export FORCE=1
H3='{h1, h2, h3}'; A2='{a1, a2}'; H4='{h1, h2, h3, h4}'; A3='{a1, a2, a3}'; H5='{h1, h2, h3, h4, h5}'; A4='{a1, a2, a3, a4}'
INV=TypeOK,InvNoReplay,InvNoReplayV,InvNoRejoin,InvNoHarm,InvNoStaleVoid,InvNoHoard,InvBanned,InvQuorum
export TMO=900
./ws.sh WS7_n5_t5_i3_nolag "$H3" "$A2" 2 3 seq seq $INV 5 3 2 FALSE 0 1 TRUE 1 FALSE FALSE 3
./ws.sh WS7_n7_t5_nolag "$H4" "$A3" 3 4 seq seq $INV 5 3 2 FALSE 0 1 TRUE
./ws.sh WS7_n7_h_t4_nolag "$H5" "$A2" 3 4 seq seq $INV 4 3 2 FALSE 0 1 TRUE
./ws.sh WS7_n9_s_nolag "$H5" "$A4" 3 5 seq seq $INV 3 2 1 FALSE 0 1 TRUE
./ws.sh WS7_n9_t4_nolag "$H5" "$A4" 3 5 seq seq $INV 4 3 2 FALSE 0 1 TRUE
ALL=InvSunsetNoExtend,InvSunsetEitherFirst,InvNoDepAfterHeight,InvTierDeterministic,InvOpenKofM,InvRunoffExitReachable,InvNoOneWay,InvNoG2Single
export TMO=600
./tier.sh T7_k7m10_n2 $ALL TierMonotone M=10 K=7 NH=7 SUN=16 'NSet={9, 20}' HaltOK=FALSE
./tier.sh T7_k5m7_n3 $ALL TierMonotone M=7 K=5 NH=4 SUN=10 'NSet={3, 20, 262}' SkipBud=3
echo "$(date +%H:%M:%S) NOTE lists/10_tail.sh finished" >> results.log
