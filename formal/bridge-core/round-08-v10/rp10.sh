#!/bin/bash
# usage: rp10.sh <name> <invs> [K=V ...]   (module CoreV9Repin; defaults = v9 text, day steps, PD = {2, 9, 16}, one chain from an empty bank)
HERE="$(cd "$(dirname "$0")" && pwd)"; name="$1"; invs="$2"; shift 2
declare -A K=([U]=1 [PD]='{2, 9, 16}' [SLOTS]=4 [VB]=0 [VRP]=7 [VADD]=1 [VCAP]=4 [VLAT]=0 [PROPMAX]=16 [VoidCnt]='"first"' [LandBy]=39)
for kv in "$@"; do K[${kv%%=*}]="${kv#*=}"; done
args=(); for k in "${!K[@]}"; do args+=("$k = ${K[$k]}"); done
"$HERE/gen10.sh" CoreV9Repin "$name" "$invs" "" "${args[@]}"
