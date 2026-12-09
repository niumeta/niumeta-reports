#!/bin/bash
cd "$(dirname "$0")/.."
tail --pid=1229451 -f /dev/null
./runlist.sh lists/17_c1_7_again.sh
