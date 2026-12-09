#!/bin/bash
# raise the small lane to 4 workers once no 6-worker JVM is alive (keeps the total <= 8)
cd "$(dirname "$0")"
while ps -eo args | grep '[t]la2tools' | grep -q -- '-workers 6'; do sleep 5; done
echo "4 4" > LANES; echo "$(date +%H:%M:%S) NOTE lanes switched to 4 + 4 workers (was 6 + 2)" >> results.log
