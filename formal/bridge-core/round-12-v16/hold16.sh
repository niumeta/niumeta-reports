#!/bin/bash
# usage: hold16.sh <name> <invs> <props> [K=V ...]   (module CoreV16Hold)
HERE="$(cd "$(dirname "$0")" && pwd)"; name="$1"; invs="$2"; props="$3"; shift 3
declare -A K=([ND]=2 [NF]=1 [NOM]=2 [DLY]=1 [HMAX]=5 [OPS]=1 [FDEB]=1 [Mode]='{}' [Rogue]=TRUE [OldReg]=TRUE [ADef]=FALSE [SwapOn]=TRUE [StallOn]=TRUE
  [Latch]=FALSE [ExpCap]=FALSE [GuaCap]=FALSE [ExitOn]=TRUE)
for kv in "$@"; do K[${kv%%=*}]="${kv#*=}"; done
args=(); for k in "${!K[@]}"; do args+=("$k = ${K[$k]}"); done
"$HERE/gen16.sh" CoreV16Hold "$name" "$invs" "$props" "${args[@]}"
