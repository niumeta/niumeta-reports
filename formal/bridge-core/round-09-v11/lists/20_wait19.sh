#!/bin/bash
cd "$(dirname "$0")/.."
tail --pid=$(cat .tail2.pid) -f /dev/null
./runlist.sh lists/19_last.sh
