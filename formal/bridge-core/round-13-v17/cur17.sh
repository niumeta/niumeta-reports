#!/bin/bash
# usage: cur17.sh <name> <invs> <props> [K=V ...]   (module CoreV17Cursor)
HERE="$(cd "$(dirname "$0")" && pwd)"; name="$1"; invs="$2"; props="$3"; shift 3
declare -A K=([NMAX]=6 [FAKE]=99 [MAT]=1 [ND]=3 [FFGBroken]=TRUE [GLCCap]=FALSE [CurMode]='"all3"' [Mode]='{}')
for kv in "$@"; do K[${kv%%=*}]="${kv#*=}"; done
args=(); for k in "${!K[@]}"; do args+=("$k = ${K[$k]}"); done
"$HERE/gen17.sh" CoreV17Cursor "$name" "$invs" "$props" "${args[@]}"
