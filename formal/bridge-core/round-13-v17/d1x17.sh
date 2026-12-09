#!/bin/bash
# usage: d1x17.sh <name> <invs> <props> [K=V overrides ...]   (module CoreV17D1Auth; MCEXTRA / CFGEXTRA pass through)
# defaults = d1x.sh of round 12 + the neutral values of the round-13 constants (V17 = {} /\ PIL = 0 is the v16 module).
# TEXT (environment):
#   1 | 17 : the v17 text = V11 = V12 = V13 = ALL, V14 = {"nodisp2", "fbwait", "tseff"} (rotmono deleted), V17 = {"piob"}
#            (CRV-NODE-13 v17 (d2) obligation), CMP "lt", TS "nonstrict", D2Reuse FALSE, Mode {"d2_final"}
#   170    : the same WITHOUT the obligation (V17 = {}): appendix C.1 #1 as written (the P-i by the scenario switch PiUrg,
#            if the configuration sets it) and the negative control of C.1 #2
#   16     : the v16 text (V14 with rotmono, V17 = {});  13 / 12: the v13 / v12 text
# presets: V14=ALL -> the three v17 switches;  V14=ALL16 -> the four of v16;  V17=ALL -> {"piob"}
HERE="$(cd "$(dirname "$0")" && pwd)"; name="$1"; invs="$2"; props="$3"; shift 3
declare -A K=([EPOCH]=7 [MAXAGE]=26 [TLOCK]=21 [PEXP]=30 [TP]=2 [RPROP]=3 [REXEC]=25 [AW]=26 [SunH]=35 [SunE]=35 [TMAX]=84
  [NVals]='{10, 129}' [FN]='{10, 129}' [Mode]='{}' [GradMay]=FALSE [SmallCap]=FALSE [Coop]=FALSE [D2On]=TRUE [SelfOn]=TRUE [D2Cap]=FALSE
  [RegBug]=FALSE [WitBreak]=FALSE [ExitMay]=FALSE [WithExit]=FALSE [EXITD]=35 [ALIVE2]=14 [OtherStall]=FALSE
  [V10]='{}' [ELEN]='{7}' [D2Closed]=TRUE [Cap129]=FALSE [RForge]='"none"' [VK]=0 [VLAT]=0 [T0Stay]=FALSE [WithRepl]=FALSE [DEVB]=24 [XSelf]='"latest"'
  [V11]='{}' [TS]='"strict"' [CMP]='"le"' [RegOut]=999 [D2Reuse]=TRUE [ASM]=51
  [V12]='{}' [Role]='"D1"' [LagX]=0 [ESEQ]=0 [CapTo]=999 [PiUrg]=FALSE [StopOn]=FALSE [OthCap]=FALSE [CosOn]=FALSE [SigKeep]=FALSE [E5]=1 [PLAT]=0 [NoDispPi]=FALSE
  [V13]='{}' [C13]='{}' [TsBack]=0 [D2NoX]=FALSE [HeldSig]='"none"' [KeyDrop]=FALSE [PSigX]=FALSE [XLAT]=0
  [V14]='{}' [SPLAG]=1 [RegBack]=9999 [NBK]=0
  [V17]='{}' [PIL]=0)
case "${TEXT:-0}" in 1|12|13|16|17|170) K[V11]=ALL; K[V12]=ALL; K[CMP]='"lt"'; K[TS]='"nonstrict"'; K[D2Reuse]=FALSE; K[Mode]='{"d2_final"}';; esac
case "${TEXT:-0}" in 1|13|16|17|170) K[V13]=ALL;; esac
case "${TEXT:-0}" in 16) K[V14]=ALL16;; 1|17|170) K[V14]=ALL;; esac
case "${TEXT:-0}" in 1|17) K[V17]=ALL;; esac
for kv in "$@"; do K[${kv%%=*}]="${kv#*=}"; done
case "${K[V10]}" in ALL) K[V10]='{"sp", "ord", "disp", "dead", "xsel", "d2w"}';; ALLP) K[V10]='{"sp", "ord", "disp", "dead", "xsel", "d2w", "pii"}';; esac
case "${K[V11]}" in ALL) K[V11]='{"pgen", "pii2", "xhead", "d2x", "hold", "apx"}';; esac
case "${K[V12]}" in ALL) K[V12]='{"hold12", "pgenrole"}';; esac
case "${K[V13]}" in ALL) K[V13]='{"nodisp", "fbfinal", "tsmono", "c14", "a51"}';; esac
case "${K[V14]}" in ALL) K[V14]='{"nodisp2", "fbwait", "tseff"}';; ALL16) K[V14]='{"nodisp2", "fbwait", "rotmono", "tseff"}';; esac
case "${K[V17]}" in ALL) K[V17]='{"piob"}';; esac
args=(); for k in "${!K[@]}"; do args+=("$k = ${K[$k]}"); done
"$HERE/gen17.sh" CoreV17D1Auth "$name" "$invs" "$props" "${args[@]}"
