#!/bin/bash
# 用法：在含 tla2tools.jar 的目录运行；结果写 tlc_results.txt
for c in *.cfg; do n=${c%.cfg}; m=KeySetRotation; [[ $n == latch_* ]] && m=LatchOrder; [[ $n == g* ]] && m=GuardianGate
r=$(nice -n 19 timeout 900 java -Xmx8g -XX:+UseParallelGC -cp tla2tools.jar tlc2.TLC -workers 8 -metadir m_$n -config $c $m.tla 2>&1)
v=$(echo "$r" | grep -E "No error has been found|violated|^Error: .*(Unknown|Parsing|eval)" | head -1 | sed 's/^ *//'); s=$(echo "$r" | grep -oE "[0-9,]+ distinct states found" | tail -1)
echo "$n | $s | $v"; rm -rf m_$n; done
