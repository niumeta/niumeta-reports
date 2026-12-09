#!/bin/bash
# usage: bk13.sh <name> <invs> <props> [K=V ...]   (module CoreV13BKey; seats are model values)
# SYMMETRY over all seats only when D1S = Seats and WS is {} (the default); otherwise pass PERM='{s1, s2, ...}' (a set of
# seats the configuration treats alike) or nothing (no symmetry).
HERE="$(cd "$(dirname "$0")" && pwd)"; name="$1"; invs="$2"; props="$3"; shift 3
declare -A K=([Seats]='{s1, s2, s3, s4, s5}' [D1S]='{s1, s2, s3, s4, s5}' [WS]='{}' [TACT]=5 [BB]=53 [BG]=35 [U14]=14 [WU]=35 [EVH]=33 [DELTA]=0 [DRIFT]=0 [BRATE]=10
  [ASM]=51 [MAXAGE]=26 [TLOCK]=21 [EPOCH]=7 [TP]=2 [CUTS]='{16, 17, 18, 23}' [XD]='{13, 14, 15, 20, 21, 22}' [RK]='{}' [ED]='{}' [TMAX]=100
  [StartMode]='"lastd1"' [BindMode]='"and"' [KeyMode]='"id"' [EbmrMode]='"bound"' [WMode]='"max"' [NoSelect]=TRUE [ApxOn]=TRUE [AdvOn]=TRUE [Pure]=FALSE
  [HonSwap]=FALSE [EXITD]=35 [ALIVE2]=14 [WKS]='{0}')
for kv in "$@"; do K[${kv%%=*}]="${kv#*=}"; done
args=(); for k in "${!K[@]}"; do args+=("$k = ${K[$k]}"); done
perm="${PERM:-}"; [ -z "$perm" ] && [ "${K[D1S]}" = "${K[Seats]}" ] && [ "${K[WS]}" = "{}" ] && perm="Seats"
if [ "$perm" = Seats ]; then MCEXTRA="Perm == Permutations(Seats)" CFGEXTRA="SYMMETRY Perm" "$HERE/gen13.sh" CoreV13BKey "$name" "$invs" "$props" "${args[@]}"
elif [ -n "$perm" ] && [ "$perm" != none ]; then MCEXTRA="CONSTANT SymS
Perm == Permutations(SymS)" CFGEXTRA="SYMMETRY Perm" "$HERE/gen13.sh" CoreV13BKey "$name" "$invs" "$props" "${args[@]}" "SymS = $perm"
else "$HERE/gen13.sh" CoreV13BKey "$name" "$invs" "$props" "${args[@]}"; fi
