#!/bin/bash
# usage: tier8.sh <name> <invariants> <properties> [Key=Value ...]     CoreV8Tier with the round-5 small defaults
HERE="$(cd "$(dirname "$0")" && pwd)"; name="$1"; invs="$2"; props="$3"; shift 3
declare -A P=( [M]=4 [K]=3 [NH]=2 [SUN]=6 [EX]=4 [NSet]='{3, 9, 20, 262}' [HaltOK]=TRUE [SkipBud]=99 [CountMode]='"kofm"' [SunsetMode]='"both"' [Mut]='{}' [MultiShard]=FALSE [FastChain]=FALSE [RunoffMode]='"v8"')
for kv in "$@"; do k="${kv%%=*}"; v="${kv#*=}"; [ -n "${P[$k]+x}" ] || { echo "bad key $k"; exit 2; }
  case "$k" in CountMode|SunsetMode|RunoffMode) v="\"$v\"";; Mut) v="{\"$v\"}";; esac; P[$k]="$v"; done
args=(); for k in M K NH SUN EX NSet HaltOK SkipBud CountMode SunsetMode Mut MultiShard FastChain RunoffMode; do args+=("$k = ${P[$k]}"); done
"$HERE/gen8.sh" CoreV8Tier "$name" "TypeOK,$invs" "$props" "${args[@]}"
