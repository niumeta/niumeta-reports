#!/bin/bash
# usage: ws8b.sh (module CoreV8WdSet2; extra keys HoldAll MergeRule) <name> <Hon> <Adv> <T> <MAJ> <invs> <TMAX> <TTL> <GRACE> <SignLag> <VoidW> <WdW> <v8 preset> [K=V overrides ...]
#   preset v7   = all v8 switches off (must reproduce the round-5 state counts)
#          v8   = WdMaj + Tol + Leftover, EmptyWd = "revert" (the v8 text)
#          v8s  = the same with EmptyWd = "skip" (candidate fix)
HERE="$(cd "$(dirname "$0")" && pwd)"; name="$1"; shift; hon="$1"; adv="$2"; t="$3"; maj="$4"; invs="$5"; tmax="$6"; ttl="$7"; gr="$8"; lag="$9"; vw="${10}"; ww="${11}"; pre="${12}"; shift 12
declare -A K=([BindWd]='"seq"' [BindVoid]='"seq"' [Atomic]=TRUE [CondHold]=1 [VoidAtStart]=FALSE [CountInv]=FALSE [MaxInst]=2 [ISSUE_W]=1 [Ban]=TRUE
  [Tol]=FALSE [WdMaj]=FALSE [EmptyWd]='"revert"' [Leftover]=FALSE [Hold]=0 [CondFalseMax]=99 [TrackAdv]=FALSE [HoldAll]=FALSE [MergeRule]='"none"')
case "$pre" in v8) K[Tol]=TRUE; K[WdMaj]=TRUE; K[Leftover]=TRUE;; v8s) K[Tol]=TRUE; K[WdMaj]=TRUE; K[Leftover]=TRUE; K[EmptyWd]='"skip"';; esac
for kv in "$@"; do K[${kv%%=*}]="${kv#*=}"; done
args=(); for k in "${!K[@]}"; do args+=("$k = ${K[$k]}"); done
CFGEXTRA="SYMMETRY Sym" "$HERE/gen8.sh" CoreV8WdSet2 "$name" "$invs,TrackInv" "" "Hon = $hon" "Adv = $adv" "T_STOP = $t" "MAJ = $maj" "TMAX = $tmax" "TTL = $ttl" "GRACE = $gr" "SignLag = $lag" "VoidW = $vw" "WdW = $ww" "${args[@]}"
