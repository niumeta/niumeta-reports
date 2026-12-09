#!/bin/bash
# 每个（占池, 换出, 能力, 断网）在 w、c 网格上取“≥43 席时间”最大者（并列看均值），再以 3 个新种子、100 万高度复跑
cd "$(dirname "$0")"; gcc -O3 -march=native -o sb seat_bias.c; gcc -O3 -march=native -DBAN=0 -o sb0 seat_bias.c; gcc -O3 -march=native -DBAN=600 -o sb600 seat_bias.c; gcc -O3 -march=native -DCAP=42 -o sbcap seat_bias.c; export T=${T:-150000}
one(){ set -- $1; al=$1; pm=$2; cp=$3; q=$4; b=${5:-sb}; if [ $((cp&23)) = 0 ]; then W=0; C=0; else
 best=$(for w in 0 0.15 0.3 0.6 1.0; do for c in 0 0.1 0.2 0.35 0.6 1.0; do echo "$(./$b $al $pm $cp $q $w $c $T 11) $w $c"; done; done | awk '{print $14, $8, $(NF-1), $NF}' | sort -k1,1gr -k2,2gr | head -1); set -- $best; W=$3; C=$4; fi
 for s in 21 22 23; do ./$b $al $pm $cp $q $W $C 1000000 $s | sed "s/^/$b /"; done; }
export -f one
for al in 15 20 25 30; do for pm in 1 2; do for x in "0 0" "1 0" "5 0" "3 0.05" "3 0.2" "3 1" "8 0" "9 0"; do echo "$al $pm $x"; done; done
  for x in "1 0 sb0" "1 0 sb600" "16 0 sb" "3 0.2 sbcap"; do echo "$al 2 $x"; done; done | nice -n 19 xargs -P ${P:-40} -I{} bash -c 'one "{}"' > out_seat.txt
