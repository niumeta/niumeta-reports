#!/bin/bash
# PRIORITY 4 (appendix C.3): the round-5 bounded items, re-run with the v8 switches where the module has them.  Replaces 06_c3.sh (never started); shorter caps.
cd "$(dirname "$0")/.."
H3='{h1, h2, h3}'; A2='{a1, a2}'; H4='{h1, h2, h3, h4}'; A3='{a1, a2, a3}'; H5='{h1, h2, h3, h4, h5}'; A4='{a1, a2, a3, a4}'
B8=TypeOK,InvNoReplay,InvNoReplayV,InvNoRejoin,InvNoHarm,InvNoStaleVoid,InvNoHoard,InvBanned,InvQuorumV8,InvTolerant,InvNoAdvEnd
export TMO=240
# #32 message layer: N = 7 to 5 ticks, N = 9, three stop instances
./ws8.sh WS8_n7_t5_nolag "$H4" "$A3" 3 4 $B8 5 3 2 FALSE 0 1 v8s TrackAdv=TRUE
./ws8.sh WS8_n9_t4_nolag "$H5" "$A4" 4 5 $B8 4 3 2 FALSE 0 1 v8s TrackAdv=TRUE
./ws8.sh WS8_n5_inst3_t5 "$H3" "$A2" 2 3 $B8 5 2 1 FALSE 0 1 v8s TrackAdv=TRUE MaxInst=3
# #33 K-1: v6 binding negative control at 1 h steps; v8 rule, single-seat joins / leaves, latency 6 h
INV=TypeOK,InvNoNewLever,InvBrake,InvRelease,InvOnce
./wd8.sh W8n_V6hash_n129_a64_h1_vl1_fine 129 44 65 64 44 24 1 1 V6 since TypeOK,InvNoNewLever v7 Fine=TRUE
TMO=240 ./wd8.sh W8_v8_n129_a64_h1_vl1_fine 129 44 65 64 44 24 1 1 V7 since $INV,InvBelow,InvNoAdvEnd v8 Fine=TRUE
TMO=240 ./wd8.sh W8_v8_n129_a64_h1_vl6_fine 129 44 65 64 44 24 1 6 V7 since $INV,InvBelow,InvNoAdvEnd v8 Fine=TRUE
# #34 / #35 main model
TMO=180 ./batch8.sh lists/M8c3.txt
# #36 forced request, D2 captured
lq() { name="$1"; invs="$2"; shift 2
  declare -A P=( [GateL]=TRUE [Anchor]=TRUE [GateQ]=TRUE [D49b]=TRUE [Adv]='"none"' [Flood]=0 [OutMax]=0 [EthOutMax]=0 [AllowServe]=FALSE [Sparse]=TRUE [ModeSet]='{}' [LAbs]=FALSE [WaitMax]=160 [RealMin]=0 [WCAP]=161 [Delay]=2 [FenceN]=56 [Ckpt]=2 [TTLs]=60 [FenceM]=60 [FenceD2]=60 )
  for kv in "$@"; do k="${kv%%=*}"; v="${kv#*=}"; P[$k]="$v"; done
  args=(); for k in GateL Anchor GateQ D49b Adv Flood OutMax EthOutMax AllowServe Sparse ModeSet LAbs WaitMax RealMin WCAP Delay FenceN Ckpt TTLs FenceM FenceD2; do args+=("$k = ${P[$k]}"); done
  ./gen8.sh CoreV7LQ "$name" "TrackWait,TrackLive${invs:+,$invs}" "" "${args[@]}"; }
TMO=420 lq L30_D2_d2 InvServe GateL=FALSE Adv='"D2"' Flood=1
# #37 cold start: real window counts with InvSunsetCurrent; Quota with n-hat over 3 sets
ALL8=InvSunsetFixed,InvSunsetCurrent,InvTierDeterministic,InvOpenKofM,InvRunoffExitReachable,InvNoOneWay,InvNoG2Single
TMO=240 ./tier8.sh T8_k7m10_n2 $ALL8 TierMonotone8 M=10 K=7 NH=7 SUN=16 'NSet={9, 20}' HaltOK=FALSE
TMO=240 ./tier8.sh T8_k5m7_n3 $ALL8 TierMonotone8 M=7 K=5 NH=4 SUN=10 'NSet={3, 20, 262}' SkipBud=3
Q() { local name="$1" invs="$2"; shift 2
  declare -A P=( [NH]=3 [NSet]='{4, 9, 20, 232}' [QMode]='"min"' [FloorAlways]=FALSE [DMode]='"max"' [PayMode]='"min"' [CapG]=TRUE [Breach]=FALSE [DepAfter]=FALSE [Honest]=TRUE )
  for kv in "$@"; do k="${kv%%=*}"; val="${kv#*=}"; case "$k" in QMode|DMode|PayMode) val="\"$val\"";; esac; P[$k]="$val"; done
  args=(); for k in NH NSet QMode FloorAlways DMode PayMode CapG Breach DepAfter Honest; do args+=("$k = ${P[$k]}"); done
  ./gen8.sh CoreV7Quota "$name" "TypeOK,$invs" "" "${args[@]}"; }
QALL=InvBootDepositCap,InvBootOutflowRate,InvBootPerCkpt,InvDrainCapacity,InvNHatSmoothing
TMO=240 Q Q8_base $QALL
TMO=240 Q Q8n_flooralways_dep InvBootDepositCap FloorAlways=TRUE
# #38 synthesis
S=InvConsumeWitnessed,InvBASetsFromWitnessed,InvBAStall,InvUnbond,InvUnbondT,InvUnbondM,InvAnchorAge,InvLatch,InvNoPreOpenExit,InvNoOneWay,InvBootPerCkpt
TMO=300 ./ba8.sh S8_lucky3_tb2 $S Lucky=3 TBud=2 TRun=2
# #39 veto side, single-seat joins / leaves (round-5 module: the v8 majority rule of voidVeto is only in the message layer)
vw() { ./gen8.sh CoreV7VetoWd "$1" "TypeOK,InvVetoRelease,InvVetoBrake,InvVoidDelay" "" "N = 129" "T_STOP = 44" "MAJ = 65" "A = $2" "HV = 44" 'Rule = "WD"' "VL = 1" "RelD = 3" "Fine = TRUE" "Same = TRUE"; }
TMO=240 vw V8_WD_n129_a44_hv44_vl1_fine 44
TMO=240 vw V8_WD_n129_a64_hv44_vl1_fine 64
echo "$(date +%H:%M:%S) NOTE lists/06b_c3.sh finished" >> results.log
