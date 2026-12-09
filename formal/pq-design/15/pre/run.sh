#!/bin/sh
# 在源机器运行：nice 19、至多 4 个 worker、堆 8 GiB。用法：./run.sh <tla2tools.jar> [配置名…]
JAR="$1"; shift
[ $# -eq 0 ] && set -- $(ls *.cfg | sed 's/\.cfg$//')
for c in "$@"; do
  d=$(mktemp -d)
  nice -n 19 java -Xmx8g -XX:+UseParallelGC -cp "$JAR" tlc2.TLC -workers 4 -metadir "$d" \
       -config "$c.cfg" MCpre.tla > "out/$c.out" 2>&1
  rm -rf "$d"; rm -f MCpre_TTrace_*
  r=$(grep -E "No error has been found|Invariant .* is violated|Error:" "out/$c.out" | head -1)
  s=$(grep -E "distinct states found, 0 states left" "out/$c.out" | tail -1)
  echo "$c | $r | $s"
done
