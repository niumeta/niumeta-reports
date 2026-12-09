#!/bin/bash
# 汇总 out_seat.txt：三个种子取平均，首次时刻取最早
awk '{k=$1" "$2" "$3" "$4" "$5; n[k]++; m[k]+=$9; a[k]+=$13; b[k]+=$15; c[k]+=$17; if($19>0&&(!(k in f)||$19<f[k]))f[k]=$19; if($21>0&&(!(k in g)||$21<g[k]))g[k]=$21; if($11>x[k])x[k]=$11} END{for(k in n) printf "%s 平均 %.1f 席（%.1f%%） 最多 %d ≥31 %.4f ≥43 %.5f ≥69 %.5f 首次≥43 %s 首次≥69 %s\n",k,m[k]/n[k],m[k]/n[k]/1.29,x[k],a[k]/n[k],b[k]/n[k],c[k]/n[k],(k in f)?f[k]:"无",(k in g)?g[k]:"无"}' "$(dirname "$0")/out_seat.txt" | sort -V
