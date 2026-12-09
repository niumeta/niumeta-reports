#!/bin/bash
# usage: ws10.sh (module CoreV10WdSet2: + JoinRule, R7; default JoinRule "v9", R7 TRUE = CoreV9WdSet2) <name> <Hon> <Adv> <T> <MAJ> <invs> <TMAX> <TTL> <GRACE> <SignLag> <VoidW> <WdW> <preset> [K=V overrides ...]   (module CoreV9WdSet)
#   preset v7 / v8 / v8s as ws8b.sh (v9 switches off: must reproduce CoreV8WdSet2);  v9 = v8s + MergeRule "v9" + R5 "wait" + HoldMode "line" + KeepOld + TrackJoin
HERE="$(cd "$(dirname "$0")" && pwd)"; name="$1"; shift; hon="$1"; adv="$2"; t="$3"; maj="$4"; invs="$5"; tmax="$6"; ttl="$7"; gr="$8"; lag="$9"; vw="${10}"; ww="${11}"; pre="${12}"; shift 12
declare -A K=([BindWd]='"seq"' [BindVoid]='"seq"' [Atomic]=TRUE [CondHold]=1 [VoidAtStart]=FALSE [CountInv]=FALSE [MaxInst]=2 [ISSUE_W]=1 [Ban]=TRUE
  [Tol]=FALSE [WdMaj]=FALSE [EmptyWd]='"revert"' [Leftover]=FALSE [Hold]=0 [CondFalseMax]=99 [TrackAdv]=FALSE [HoldAll]=FALSE [MergeRule]='"none"'
  [R5]='"wait"' [HoldMode]='"v8"' [KeepOld]=FALSE [TrackJoin]=FALSE [InSetJoin]=TRUE [Late]="{}" [JoinRule]='"v9"' [R7]=TRUE)
case "$pre" in v8) K[Tol]=TRUE; K[WdMaj]=TRUE; K[Leftover]=TRUE;; v8s) K[Tol]=TRUE; K[WdMaj]=TRUE; K[Leftover]=TRUE; K[EmptyWd]='"skip"';;
  v9) K[Tol]=TRUE; K[WdMaj]=TRUE; K[Leftover]=TRUE; K[EmptyWd]='"skip"'; K[MergeRule]='"v9"'; K[HoldMode]='"line"'; K[KeepOld]=TRUE; K[TrackJoin]=TRUE;; esac
for kv in "$@"; do K[${kv%%=*}]="${kv#*=}"; done
args=(); for k in "${!K[@]}"; do args+=("$k = ${K[$k]}"); done
CFGEXTRA="SYMMETRY Sym" "$HERE/gen10.sh" CoreV10WdSet2 "$name" "$invs,TrackInv" "" "Hon = $hon" "Adv = $adv" "T_STOP = $t" "MAJ = $maj" "TMAX = $tmax" "TTL = $ttl" "GRACE = $gr" "SignLag = $lag" "VoidW = $vw" "WdW = $ww" "${args[@]}"
