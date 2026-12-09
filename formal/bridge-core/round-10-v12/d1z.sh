#!/bin/bash
# usage: d1z.sh <name> <invs> <props> [K=V overrides ...]   (module CoreV12D1Auth; MCEXTRA / CFGEXTRA pass through)
# defaults = d1y.sh of round 9 (V10 = {} / V11 = {} is the v9 / v10 text) + the neutral values of the round-10 constants
# (V12 = {} is the v11 text).  presets: V10=ALL / ALLP, V11=ALL as round 9;  V12=ALL -> {"hold12", "pgenrole"}
# TEXT=1 (environment): the v12 text = V11=ALL V12=ALL CMP="lt" TS="nonstrict" D2Reuse=FALSE and "d2_final" added to Mode.
HERE="$(cd "$(dirname "$0")" && pwd)"; name="$1"; invs="$2"; props="$3"; shift 3
declare -A K=([EPOCH]=7 [MAXAGE]=26 [TLOCK]=21 [PEXP]=30 [TP]=2 [RPROP]=3 [REXEC]=25 [AW]=26 [SunH]=35 [SunE]=35 [TMAX]=84
  [NVals]='{10, 129}' [FN]='{10, 129}' [Mode]='{}' [GradMay]=FALSE [SmallCap]=FALSE [Coop]=FALSE [D2On]=TRUE [SelfOn]=TRUE [D2Cap]=FALSE
  [RegBug]=FALSE [WitBreak]=FALSE [ExitMay]=FALSE [WithExit]=FALSE [EXITD]=35 [ALIVE2]=14 [OtherStall]=FALSE
  [V10]='{}' [ELEN]='{7}' [D2Closed]=TRUE [Cap129]=FALSE [RForge]='"none"' [VK]=0 [VLAT]=0 [T0Stay]=FALSE [WithRepl]=FALSE [DEVB]=24 [XSelf]='"latest"'
  [V11]='{}' [TS]='"strict"' [CMP]='"le"' [RegOut]=999 [D2Reuse]=TRUE [ASM]=51
  [V12]='{}' [Role]='"D1"' [LagX]=0 [ESEQ]=0 [CapTo]=999 [PiUrg]=FALSE [StopOn]=FALSE [OthCap]=FALSE [CosOn]=FALSE [SigKeep]=FALSE [E5]=1 [PLAT]=0 [NoDispPi]=FALSE)
if [ "${TEXT:-0}" = 1 ]; then K[V11]=ALL; K[V12]=ALL; K[CMP]='"lt"'; K[TS]='"nonstrict"'; K[D2Reuse]=FALSE; K[Mode]='{"d2_final"}'; fi
for kv in "$@"; do K[${kv%%=*}]="${kv#*=}"; done
case "${K[V10]}" in ALL) K[V10]='{"sp", "ord", "disp", "dead", "xsel", "d2w"}';; ALLP) K[V10]='{"sp", "ord", "disp", "dead", "xsel", "d2w", "pii"}';; esac
case "${K[V11]}" in ALL) K[V11]='{"pgen", "pii2", "xhead", "d2x", "hold", "apx"}';; esac
case "${K[V12]}" in ALL) K[V12]='{"hold12", "pgenrole"}';; esac
args=(); for k in "${!K[@]}"; do args+=("$k = ${K[$k]}"); done
"$HERE/gen12.sh" CoreV12D1Auth "$name" "$invs" "$props" "${args[@]}"
