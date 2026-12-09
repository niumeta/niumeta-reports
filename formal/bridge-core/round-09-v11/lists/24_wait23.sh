#!/bin/bash
cd "$(dirname "$0")/.."
tail --pid=$(cat .w21.pid) -f /dev/null
./runlist.sh lists/23_grad_c.sh
