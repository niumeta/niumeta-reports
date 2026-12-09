#!/bin/bash
# usage: runlist.sh <list script>    one list at a time (flock .qlock): the whole round is ONE serial queue
HERE="$(cd "$(dirname "$0")" && pwd)"
exec 7>"$HERE/.qlock"; flock 7
"$1" > "${1%.sh}.out" 2>&1
echo "$(date +%H:%M:%S) NOTE $1 finished" >> "$HERE/results.log"
