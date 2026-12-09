#!/bin/bash
cd "$(dirname "$0")/.."
tail --pid=$(cat .w29.pid) -f /dev/null
./runlist.sh lists/31_grad_g.sh
