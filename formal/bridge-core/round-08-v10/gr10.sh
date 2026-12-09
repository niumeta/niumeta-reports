#!/bin/bash
# usage: gr10.sh <name> <invs> <props> [K=V ...]   (module CoreV10Grad, scaled defaults: G 4 for 183, 3 of 4 for 7 of 10, backstop window 9)
HERE="$(cd "$(dirname "$0")" && pwd)"; name="$1"; invs="$2"; props="$3"; shift 3
declare -A K=([G]=4 [M]=4 [K]=3 [NH]=2 [BACK]=9 [SUNE]=11 [TMAX]=14 [NSet]='{3, 9, 262}' [Elig]=TRUE [HaltOK]=TRUE [GradMode]='"run"' [CrossMode]='"v9"' [GateMut]='"none"' [ForgePV]=FALSE [TrackBad]=FALSE)
for kv in "$@"; do K[${kv%%=*}]="${kv#*=}"; done
args=(); for k in "${!K[@]}"; do args+=("$k = ${K[$k]}"); done
"$HERE/gen10.sh" CoreV10Grad "$name" "$invs" "$props" "${args[@]}"
