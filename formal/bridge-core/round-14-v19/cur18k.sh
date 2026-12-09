#!/bin/bash
# usage: cur18k.sh <name> <invs> <props> [K=V ...]   (module CoreV18CursorK; V248)   SPECNAME=FairSpec for the liveness runs
HERE="$(cd "$(dirname "$0")" && pwd)"; name="$1"; invs="$2"; props="$3"; shift 3
declare -A K=([NMAX]=6 [FAKE]=99 [MAT]=1 [ND]=3 [FFGBroken]=TRUE [GLCCap]=FALSE [CurMode]='"all3"' [Mode]='{}' [SW]=3 [FKEY]=0)
for kv in "$@"; do K[${kv%%=*}]="${kv#*=}"; done
args=(); for k in "${!K[@]}"; do args+=("$k = ${K[$k]}"); done
"$HERE/gen19.sh" CoreV18CursorK "$name" "$invs" "$props" "${args[@]}"
