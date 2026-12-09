#!/bin/bash
cd "$(dirname "$0")/.."
tail --pid=$(cat .w19.pid) -f /dev/null
./runlist.sh lists/21_last2.sh
