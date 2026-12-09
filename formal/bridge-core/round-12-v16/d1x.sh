#!/bin/bash
# usage: d1x.sh <name> <invs> <props> [K=V overrides ...]   (module CoreV16D1Auth; MCEXTRA / CFGEXTRA pass through)
# defaults = d1w.sh of round 11 + the neutral values of the round-12 constants (V14 = {} is the v13 module).
# presets: V10=ALL / ALLP, V11=ALL, V12=ALL, V13=ALL as before;  V14=ALL -> {"nodisp2", "fbwait", "rotmono", "tseff"}
# TEXT=1 (environment): the v16 text = V11=ALL V12=ALL V13=ALL V14=ALL CMP="lt" TS="nonstrict" D2Reuse=FALSE Mode {"d2_final"}
#   ("tsmono" of V13 is overridden by "tseff" inside the module: D2-16 v14 replaces D2-16 v13).
# TEXT=13: the v13 text (V14 = {}).  TEXT=12: the v12 text (V13 = V14 = {}).
HERE="$(cd "$(dirname "$0")" && pwd)"; name="$1"; invs="$2"; props="$3"; shift 3
declare -A K=([EPOCH]=7 [MAXAGE]=26 [TLOCK]=21 [PEXP]=30 [TP]=2 [RPROP]=3 [REXEC]=25 [AW]=26 [SunH]=35 [SunE]=35 [TMAX]=84
  [NVals]='{10, 129}' [FN]='{10, 129}' [Mode]='{}' [GradMay]=FALSE [SmallCap]=FALSE [Coop]=FALSE [D2On]=TRUE [SelfOn]=TRUE [D2Cap]=FALSE
  [RegBug]=FALSE [WitBreak]=FALSE [ExitMay]=FALSE [WithExit]=FALSE [EXITD]=35 [ALIVE2]=14 [OtherStall]=FALSE
  [V10]='{}' [ELEN]='{7}' [D2Closed]=TRUE [Cap129]=FALSE [RForge]='"none"' [VK]=0 [VLAT]=0 [T0Stay]=FALSE [WithRepl]=FALSE [DEVB]=24 [XSelf]='"latest"'
  [V11]='{}' [TS]='"strict"' [CMP]='"le"' [RegOut]=999 [D2Reuse]=TRUE [ASM]=51
  [V12]='{}' [Role]='"D1"' [LagX]=0 [ESEQ]=0 [CapTo]=999 [PiUrg]=FALSE [StopOn]=FALSE [OthCap]=FALSE [CosOn]=FALSE [SigKeep]=FALSE [E5]=1 [PLAT]=0 [NoDispPi]=FALSE
  [V13]='{}' [C13]='{}' [TsBack]=0 [D2NoX]=FALSE [HeldSig]='"none"' [KeyDrop]=FALSE [PSigX]=FALSE [XLAT]=0
  [V14]='{}' [SPLAG]=1 [RegBack]=9999 [NBK]=0)
case "${TEXT:-0}" in 1|12|13) K[V11]=ALL; K[V12]=ALL; K[CMP]='"lt"'; K[TS]='"nonstrict"'; K[D2Reuse]=FALSE; K[Mode]='{"d2_final"}';; esac
case "${TEXT:-0}" in 1|13) K[V13]=ALL;; esac
[ "${TEXT:-0}" = 1 ] && K[V14]=ALL
for kv in "$@"; do K[${kv%%=*}]="${kv#*=}"; done
case "${K[V10]}" in ALL) K[V10]='{"sp", "ord", "disp", "dead", "xsel", "d2w"}';; ALLP) K[V10]='{"sp", "ord", "disp", "dead", "xsel", "d2w", "pii"}';; esac
case "${K[V11]}" in ALL) K[V11]='{"pgen", "pii2", "xhead", "d2x", "hold", "apx"}';; esac
case "${K[V12]}" in ALL) K[V12]='{"hold12", "pgenrole"}';; esac
case "${K[V13]}" in ALL) K[V13]='{"nodisp", "fbfinal", "tsmono", "c14", "a51"}';; esac
case "${K[V14]}" in ALL) K[V14]='{"nodisp2", "fbwait", "rotmono", "tseff"}';; esac
args=(); for k in "${!K[@]}"; do args+=("$k = ${K[$k]}"); done
"$HERE/gen16.sh" CoreV16D1Auth "$name" "$invs" "$props" "${args[@]}"
