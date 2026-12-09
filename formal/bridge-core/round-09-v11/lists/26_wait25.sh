#!/bin/bash
cd "$(dirname "$0")/.."
tail --pid=$(cat .w23.pid) -f /dev/null
./runlist.sh lists/25_grad_d.sh
