#!/bin/bash
# usage: ba.sh <name> <invs> [K=v ...]   -- CoreV5BA with the v5 defaults, overrides as K=v (strings quoted: K="x")
HERE="$(cd "$(dirname "$0")" && pwd)"; name="$1"; invs="$2"; shift 2
declare -A P=( [Shards]='{s1}' [S1]=s1 [GateC]=TRUE [Fence]=30 [AccFence]=28 [Overstay]=3 [FreshOver]=FALSE [SetSrc]='"matured"' [PerWindow]=FALSE [Alive3BA]=FALSE [N1]=5 [Strict]=TRUE [Swap]='"off"' [SwapFrom]=0 [XsMode]='"off"' [PinMode]='"matured"' [Lucky]=0 [TBud]=0 [TRun]=0 [HaltMax]=0 [Forge]=FALSE [PoolDrop]='"off"' [DropDay]=0 [StallMax]=60 [PvMax]=2 )
ORDER="Shards S1 GateC Fence AccFence Overstay FreshOver SetSrc PerWindow Alive3BA N1 Strict Swap SwapFrom XsMode PinMode Lucky TBud TRun HaltMax Forge PoolDrop DropDay StallMax PvMax"
for kv in "$@"; do k="${kv%%=*}"; v="${kv#*=}"; [ -n "${P[$k]+x}" ] || { echo "bad key $k"; exit 2; }; P[$k]="$v"; done
args=(); for k in $ORDER; do args+=("$k = ${P[$k]}"); done
echo "$*" > /dev/null
"$HERE/gen5.sh" CoreV5BA "$name" "TypeOK,TrackStall,TrackPv${invs:+,$invs}" "" "${args[@]}"
echo "$*" > "$HERE/runs/$name/override.txt"
