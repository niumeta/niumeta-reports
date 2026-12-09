#!/bin/bash
# usage: d1w.sh <name> <invs> <props> [K=V overrides ...]   (module CoreV13D1Auth; MCEXTRA / CFGEXTRA pass through)
# defaults = d1z.sh of round 10 + the neutral values of the round-11 constants (V13 = {} /\ C13 = {} is the v12 text).
# presets: V10=ALL / ALLP, V11=ALL, V12=ALL as before;  V13=ALL -> {"nodisp", "fbfinal", "tsmono", "c14", "a51"}
# TEXT=1 (environment): the v13 text = V11=ALL V12=ALL V13=ALL CMP="lt" TS="nonstrict" D2Reuse=FALSE Mode {"d2_final"}.
# TEXT=12: the v12 text (V13 = {}).
HERE="$(cd "$(dirname "$0")" && pwd)"; name="$1"; invs="$2"; props="$3"; shift 3
declare -A K=([EPOCH]=7 [MAXAGE]=26 [TLOCK]=21 [PEXP]=30 [TP]=2 [RPROP]=3 [REXEC]=25 [AW]=26 [SunH]=35 [SunE]=35 [TMAX]=84
  [NVals]='{10, 129}' [FN]='{10, 129}' [Mode]='{}' [GradMay]=FALSE [SmallCap]=FALSE [Coop]=FALSE [D2On]=TRUE [SelfOn]=TRUE [D2Cap]=FALSE
  [RegBug]=FALSE [WitBreak]=FALSE [ExitMay]=FALSE [WithExit]=FALSE [EXITD]=35 [ALIVE2]=14 [OtherStall]=FALSE
  [V10]='{}' [ELEN]='{7}' [D2Closed]=TRUE [Cap129]=FALSE [RForge]='"none"' [VK]=0 [VLAT]=0 [T0Stay]=FALSE [WithRepl]=FALSE [DEVB]=24 [XSelf]='"latest"'
  [V11]='{}' [TS]='"strict"' [CMP]='"le"' [RegOut]=999 [D2Reuse]=TRUE [ASM]=51
  [V12]='{}' [Role]='"D1"' [LagX]=0 [ESEQ]=0 [CapTo]=999 [PiUrg]=FALSE [StopOn]=FALSE [OthCap]=FALSE [CosOn]=FALSE [SigKeep]=FALSE [E5]=1 [PLAT]=0 [NoDispPi]=FALSE
  [V13]='{}' [C13]='{}' [TsBack]=0 [D2NoX]=FALSE [HeldSig]='"none"' [KeyDrop]=FALSE [PSigX]=FALSE [XLAT]=0)
case "${TEXT:-0}" in 1|12) K[V11]=ALL; K[V12]=ALL; K[CMP]='"lt"'; K[TS]='"nonstrict"'; K[D2Reuse]=FALSE; K[Mode]='{"d2_final"}';; esac
[ "${TEXT:-0}" = 1 ] && K[V13]=ALL
for kv in "$@"; do K[${kv%%=*}]="${kv#*=}"; done
case "${K[V10]}" in ALL) K[V10]='{"sp", "ord", "disp", "dead", "xsel", "d2w"}';; ALLP) K[V10]='{"sp", "ord", "disp", "dead", "xsel", "d2w", "pii"}';; esac
case "${K[V11]}" in ALL) K[V11]='{"pgen", "pii2", "xhead", "d2x", "hold", "apx"}';; esac
case "${K[V12]}" in ALL) K[V12]='{"hold12", "pgenrole"}';; esac
case "${K[V13]}" in ALL) K[V13]='{"nodisp", "fbfinal", "tsmono", "c14", "a51"}';; esac
args=(); for k in "${!K[@]}"; do args+=("$k = ${K[$k]}"); done
"$HERE/gen13.sh" CoreV13D1Auth "$name" "$invs" "$props" "${args[@]}"
