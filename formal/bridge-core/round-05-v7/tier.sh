#!/bin/bash
# usage: tier.sh <name> <invariants> <properties> [Key=Value ...]     CoreV7Tier with small defaults; overrides by key
HERE="$(cd "$(dirname "$0")" && pwd)"; name="$1"; invs="$2"; props="$3"; shift 3
declare -A P=( [M]=4 [K]=3 [NH]=2 [SUN]=6 [EX]=4 [NSet]='{3, 9, 20, 262}' [HaltOK]=TRUE [SkipBud]=99 [CountMode]='"kofm"' [SunsetMode]='"both"' [Mut]='{}' [MultiShard]=FALSE [FastChain]=FALSE )
for kv in "$@"; do k="${kv%%=*}"; v="${kv#*=}"; [ -n "${P[$k]+x}" ] || { echo "bad key $k"; exit 2; }
  case "$k" in CountMode|SunsetMode) v="\"$v\"";; Mut) v="{\"$v\"}";; esac; P[$k]="$v"; done
args=(); for k in M K NH SUN EX NSet HaltOK SkipBud CountMode SunsetMode Mut MultiShard FastChain; do args+=("$k = ${P[$k]}"); done
"$HERE/gen7.sh" CoreV7Tier "$name" "TypeOK,$invs" "$props" "${args[@]}"
