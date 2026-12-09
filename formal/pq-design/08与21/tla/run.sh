#!/bin/bash
# run.sh 模块 配置 秒数。在源机器运行：nice 19、4 worker、-Xmx8g
J=${TLA_JAR:-〈仓库〉/spec/formal/.tools/tla2tools.jar}
cd "$(dirname "$0")"; M=$(mktemp -d 〈临时目录〉)
timeout $3 nice -n 19 java -XX:+UseParallelGC -Xmx8g -cp $J tlc2.TLC -workers 4 -metadir $M -config $2.cfg $1.tla > out_$2.txt 2>&1; rc=$?
rm -rf $M; echo "$2 rc=$rc $(grep -E 'No error|is violated|Temporal properties were|Error: [A-Z]' out_$2.txt | head -2 | tr '\n' ' ') $(grep -E 'distinct states' out_$2.txt | tail -1)"
