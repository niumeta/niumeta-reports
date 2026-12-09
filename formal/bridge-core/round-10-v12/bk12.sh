#!/bin/bash
# usage: bk12.sh <name> <invs> <props> [K=V ...]   (module CoreV12BKey; seats are model values with symmetry)
HERE="$(cd "$(dirname "$0")" && pwd)"; name="$1"; invs="$2"; props="$3"; shift 3
declare -A K=([Seats]='{s1, s2, s3, s4, s5}' [TACT]=5 [UE]=53 [DELTA]=0 [ASM]=51 [MAXAGE]=26 [TLOCK]=21 [EPOCH]=7 [TP]=2 [CUTS]='{16, 17, 18, 19, 20, 21, 22, 23}'
  [XD]='{6, 7, 8, 13, 14, 15, 20, 21, 22}' [TMAX]=100 [StartMode]='"late"' [NoSelect]=TRUE [ApxOn]=TRUE [AdvOn]=TRUE [Pure]=FALSE [HonSwap]=FALSE [EXITD]=35 [ALIVE2]=14)
for kv in "$@"; do K[${kv%%=*}]="${kv#*=}"; done
args=(); for k in "${!K[@]}"; do args+=("$k = ${K[$k]}"); done
MCEXTRA="Perm == Permutations(Seats)" CFGEXTRA="SYMMETRY Perm" "$HERE/gen12.sh" CoreV12BKey "$name" "$invs" "$props" "${args[@]}"
