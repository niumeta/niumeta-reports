#!/bin/bash
# usage: ba.sh <name> <invariants> [Key=Value ...]     CoreV7BA with the v7 defaults; overrides by key
HERE="$(cd "$(dirname "$0")" && pwd)"; name="$1"; invs="$2"; shift 2
declare -A P=( [Mat]='"direct"' [SetUpd]='"direct"' [TTL]=30 [WinCap]=0 [AccFence]=28 [MatFence]=30 [TauBase]='"pv2"' [Strict]=FALSE
  [FenceAt]='"latch"' [Forge]=0 [Lucky]=0 [TBud]=0 [TRun]=0 [HaltMax]=0 [WLag]=0 [Alive3BA]=FALSE [Swap]='"off"' [ExecLag]=0 [N1]=5 [RecMax]=20 [StallMax]=52
  [D2Fence]=30 [Repin]='"off"' [RpLag]=0 [AutoInst]=FALSE [PoolFix]=0 [NoRelent]=FALSE [KM]=10 [KK]=7 [ExitRule]='"v7"' [CapG]=TRUE [KeysLost]=FALSE [RpAt]=99 )
for kv in "$@"; do k="${kv%%=*}"; v="${kv#*=}"; [ -n "${P[$k]+x}" ] || { echo "bad key $k"; exit 2; }
  case "$k" in Mat|SetUpd|TauBase|FenceAt|Swap|Repin|ExitRule) v="\"$v\"";; esac; P[$k]="$v"; done
args=(); for k in Mat SetUpd TTL WinCap AccFence MatFence TauBase Strict FenceAt Forge Lucky TBud TRun HaltMax WLag Alive3BA Swap ExecLag N1 RecMax StallMax D2Fence Repin RpLag AutoInst PoolFix NoRelent KM KK ExitRule CapG KeysLost RpAt; do args+=("$k = ${P[$k]}"); done
"$HERE/gen7.sh" CoreV7BA "$name" "TypeOK,$invs,TrackPv,TrackStall" "" "${args[@]}"
