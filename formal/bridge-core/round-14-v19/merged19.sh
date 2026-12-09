#!/bin/bash
# usage: merged19.sh <name> <invs> <props> [K=V ...]   (module CoreV19Merged; SPECNAME=FairSpec for the liveness runs)
HERE="$(cd "$(dirname "$0")" && pwd)"; name="$1"; invs="$2"; props="$3"; shift 3
declare -A K=([ND]=2 [NF]=1 [NOM]=2 [DLY]=1 [HMAX]=4 [OPS]=0 [FDEB]=0 [KU]=1 [Mode]='{}' [Rogue]=FALSE [OldPost]=FALSE [ADef]=FALSE [EMAX]=2 [StallOn]=FALSE
  [Latch]=FALSE [ExpCap]=FALSE [GuaCap]=FALSE [ExitOn]=FALSE [SysOn]=FALSE [PrePost]=FALSE [EdgeOn]=FALSE [NS]=1 [NFQ]=0 [HotOn]=FALSE
  [FFGBroken]=TRUE [GLCCap]=FALSE [CurMode]='"all3"' [FKEY]=1 [PMAX]=2)
for kv in "$@"; do K[${kv%%=*}]="${kv#*=}"; done
args=(); for k in "${!K[@]}"; do args+=("$k = ${K[$k]}"); done
"$HERE/gen19.sh" CoreV19Merged "$name" "$invs" "$props" "${args[@]}"
