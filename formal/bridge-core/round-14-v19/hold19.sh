#!/bin/bash
# usage: hold19.sh <name> <invs> <props> [K=V ...]   (module CoreV19Hold; defaults = hold18.sh + NS=1 NFQ=0 HotOn=FALSE)
HERE="$(cd "$(dirname "$0")" && pwd)"; name="$1"; invs="$2"; props="$3"; shift 3
declare -A K=([ND]=2 [NF]=1 [NOM]=2 [DLY]=1 [HMAX]=5 [OPS]=1 [FDEB]=1 [KU]=1 [Mode]='{}' [Rogue]=TRUE [OldPost]=TRUE [ADef]=FALSE [EMAX]=1 [StallOn]=TRUE
  [Latch]=FALSE [ExpCap]=FALSE [GuaCap]=FALSE [ExitOn]=TRUE [SysOn]=FALSE [PrePost]=FALSE [EdgeOn]=FALSE [NS]=1 [NFQ]=0 [HotOn]=FALSE)
for kv in "$@"; do K[${kv%%=*}]="${kv#*=}"; done
args=(); for k in "${!K[@]}"; do args+=("$k = ${K[$k]}"); done
"$HERE/gen19.sh" CoreV19Hold "$name" "$invs" "$props" "${args[@]}"
