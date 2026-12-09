#!/bin/bash
# usage: lq7.sh <name> <invs> [K=v ...]   CoreV7LQ with v6 defaults (Delay 2; FenceN 56; Ckpt 2; TTLs 60; FenceM 60)
HERE="$(cd "$(dirname "$0")" && pwd)"; name="$1"; invs="$2"; shift 2
declare -A P=( [GateL]=TRUE [Anchor]=TRUE [GateQ]=TRUE [D49b]=TRUE [Adv]='"none"' [Flood]=0 [OutMax]=0 [EthOutMax]=0 [AllowServe]=FALSE [Sparse]=TRUE [ModeSet]='{}' [LAbs]=FALSE [WaitMax]=160 [RealMin]=0 [WCAP]=161 [Delay]=2 [FenceN]=56 [Ckpt]=2 [TTLs]=60 [FenceM]=60 [FenceD2]=60 )
ORDER="GateL Anchor GateQ D49b Adv Flood OutMax EthOutMax AllowServe Sparse ModeSet LAbs WaitMax RealMin WCAP Delay FenceN Ckpt TTLs FenceM FenceD2"
for kv in "$@"; do k="${kv%%=*}"; v="${kv#*=}"; [ -n "${P[$k]+x}" ] || { echo "bad key $k"; exit 2; }; P[$k]="$v"; done
args=(); for k in $ORDER; do args+=("$k = ${P[$k]}"); done
"$HERE/gen7.sh" CoreV7LQ "$name" "TrackWait,TrackLive${invs:+,$invs}" "" "${args[@]}"
