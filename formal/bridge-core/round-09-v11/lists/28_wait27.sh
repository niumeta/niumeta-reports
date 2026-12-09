#!/bin/bash
cd "$(dirname "$0")/.."
tail --pid=$(cat .w25.pid) -f /dev/null
./runlist.sh lists/27_grad_e.sh
