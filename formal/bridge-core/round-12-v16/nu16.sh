#!/bin/bash
# usage: nu16.sh <name> <invs> <props> [K=V ...]   (module CoreV16Nu)
HERE="$(cd "$(dirname "$0")" && pwd)"; name="$1"; invs="$2"; props="$3"; shift 3
declare -A K=([TLOCK]=21 [PEXP]=30 [AW]=26 [VG]=3 [E5]=1 [RS]=1 [FL]=1 [VK]=0 [VLAT]=1 [PRE]=2 [NMAX]=12 [TMAX]=120 [HK]=3 [Aged]=TRUE
  [AdvPi]=TRUE [AdvOp]=FALSE [NearOp]=FALSE [Mode]='{}')
for kv in "$@"; do K[${kv%%=*}]="${kv#*=}"; done
args=(); for k in "${!K[@]}"; do args+=("$k = ${K[$k]}"); done
"$HERE/gen16.sh" CoreV16Nu "$name" "$invs" "$props" "${args[@]}"
