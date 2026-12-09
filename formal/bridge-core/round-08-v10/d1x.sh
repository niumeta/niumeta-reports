#!/bin/bash
# usage: d1x.sh <name> <invs> <props> [K=V overrides ...]   (module CoreV10D1Auth; MCEXTRA / CFGEXTRA pass through)
# defaults = the round-7 defaults of d1a.sh + the neutral values of the round-8 constants (V10={} is the v9 text).
# V10 presets: V10=ALL -> the v10 contract {"sp","ord","disp","dead","xsel","d2w"}; V10=ALLP -> ALL + "pii"
HERE="$(cd "$(dirname "$0")" && pwd)"; name="$1"; invs="$2"; props="$3"; shift 3
declare -A K=([EPOCH]=7 [MAXAGE]=26 [TLOCK]=21 [PEXP]=30 [TP]=2 [RPROP]=3 [REXEC]=25 [AW]=26 [SunH]=35 [SunE]=35 [TMAX]=84
  [NVals]='{10, 129}' [FN]='{10, 129}' [Mode]='{}' [GradMay]=FALSE [SmallCap]=FALSE [Coop]=FALSE [D2On]=TRUE [SelfOn]=TRUE [D2Cap]=FALSE
  [RegBug]=FALSE [WitBreak]=FALSE [ExitMay]=FALSE [WithExit]=FALSE [EXITD]=35 [ALIVE2]=14 [OtherStall]=FALSE
  [V10]='{}' [ELEN]='{7}' [D2Closed]=TRUE [Cap129]=FALSE [RForge]='"none"' [VK]=0 [VLAT]=0 [T0Stay]=FALSE [WithRepl]=FALSE [DEVB]=24 [XSelf]='"latest"')
for kv in "$@"; do K[${kv%%=*}]="${kv#*=}"; done
case "${K[V10]}" in ALL) K[V10]='{"sp", "ord", "disp", "dead", "xsel", "d2w"}';; ALLP) K[V10]='{"sp", "ord", "disp", "dead", "xsel", "d2w", "pii"}';; esac
args=(); for k in "${!K[@]}"; do args+=("$k = ${K[$k]}"); done
"$HERE/gen10.sh" CoreV10D1Auth "$name" "$invs" "$props" "${args[@]}"
