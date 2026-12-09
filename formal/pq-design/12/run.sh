#!/bin/sh
# 在源机器本目录执行：sh run.sh  （nice 19、4 worker、-Xmx8g；状态目录放 /tmp，不留在仓内）
JAR=${TLA_JAR:-〈仓库〉/spec/formal/.tools/tla2tools.jar}
for c in PinMaturity_ok PinMaturity_neg_b8 PinMaturity_residual \
         SeatRekey_ok SeatRekey_neg_keys_in_main SeatRekey_neg_one_step SeatRekey_neg_no_limit \
         LinkExpiry_ok LinkExpiry_neg_time LinkExpiry_neg_no_live; do
  m=${c%%_*}
  d=$(mktemp -d 〈临时目录〉)
  echo "=== $c"
  nice -n 19 java -Xmx8g -XX:+UseParallelGC -cp "$JAR" tlc2.TLC -workers 4 -deadlock -noGenerateSpecTE \
       -metadir "$d" -config "$c.cfg" "$m.tla" 2>&1 \
    | grep -E "Error:|Invariant .* is violated|Model checking completed|states generated|depth of the complete|Finished in|Parsing or semantic|was violated" 
  rm -rf "$d"
done
