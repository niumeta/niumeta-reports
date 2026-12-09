#!/bin/bash
# usage: d1y.sh <name> <invs> <props> [K=V overrides ...]   (module CoreV11D1Auth; MCEXTRA / CFGEXTRA pass through)
# defaults = d1x.sh of round 8 (V10 = {} is the v9 text) + the neutral values of the round-9 constants (V11 = {} is the v10 text).
# presets: V10=ALL / ALLP as round 8;  V11=ALL -> {"pgen","pii2","xhead","d2x","hold","apx"}
HERE="$(cd "$(dirname "$0")" && pwd)"; name="$1"; invs="$2"; props="$3"; shift 3
declare -A K=([EPOCH]=7 [MAXAGE]=26 [TLOCK]=21 [PEXP]=30 [TP]=2 [RPROP]=3 [REXEC]=25 [AW]=26 [SunH]=35 [SunE]=35 [TMAX]=84
  [NVals]='{10, 129}' [FN]='{10, 129}' [Mode]='{}' [GradMay]=FALSE [SmallCap]=FALSE [Coop]=FALSE [D2On]=TRUE [SelfOn]=TRUE [D2Cap]=FALSE
  [RegBug]=FALSE [WitBreak]=FALSE [ExitMay]=FALSE [WithExit]=FALSE [EXITD]=35 [ALIVE2]=14 [OtherStall]=FALSE
  [V10]='{}' [ELEN]='{7}' [D2Closed]=TRUE [Cap129]=FALSE [RForge]='"none"' [VK]=0 [VLAT]=0 [T0Stay]=FALSE [WithRepl]=FALSE [DEVB]=24 [XSelf]='"latest"'
  [V11]='{}' [TS]='"strict"' [CMP]='"le"' [RegOut]=999 [D2Reuse]=TRUE [ASM]=51)
for kv in "$@"; do K[${kv%%=*}]="${kv#*=}"; done
case "${K[V10]}" in ALL) K[V10]='{"sp", "ord", "disp", "dead", "xsel", "d2w"}';; ALLP) K[V10]='{"sp", "ord", "disp", "dead", "xsel", "d2w", "pii"}';; esac
case "${K[V11]}" in ALL) K[V11]='{"pgen", "pii2", "xhead", "d2x", "hold", "apx"}';; esac
args=(); for k in "${!K[@]}"; do args+=("$k = ${K[$k]}"); done
"$HERE/gen11.sh" CoreV11D1Auth "$name" "$invs" "$props" "${args[@]}"
