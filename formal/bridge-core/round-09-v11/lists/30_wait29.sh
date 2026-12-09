#!/bin/bash
cd "$(dirname "$0")/.."
tail --pid=$(cat .w27.pid) -f /dev/null
./runlist.sh lists/29_grad_f.sh
